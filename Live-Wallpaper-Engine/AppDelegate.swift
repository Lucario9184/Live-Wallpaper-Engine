import ServiceManagement
import Foundation
import AppKit
import UniformTypeIdentifiers
import Combine
import IOKit.ps

final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    var windows: [WallpaperWindow] = []
    let library = WallpaperLibrary()
    var accessedURL: URL?          // currently open security-scoped URL
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        rebuild()
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil, queue: .main
        ) { [weak self] _ in self?.rebuild() }
        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.renderers.forEach { $0.pause() }
        }
        ws.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { [weak self] _ in
            self?.updatePlayback()
        }
        NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.updatePlayback()
        }
        updateRotation()
        watchPowerSource()
    }

    var renderers: [WallpaperRenderer] = []
    
    func makeRenderer() -> WallpaperRenderer? {
        guard let item = library.active else {
            return WebRenderer(html: demoHTML)   // nothing selected yet: show the demo
        }

        accessedURL?.stopAccessingSecurityScopedResource()
        accessedURL = nil

        switch item.kind {
        case .metal:
            return MetalRenderer()
        case .video:
            guard let url = library.resolve(item) else { return nil }
            accessedURL = url
            return VideoRenderer(url: url)
        case .web:
            guard let folder = library.resolve(item) else { return nil }
            accessedURL = folder
            return WebRenderer(fileURL: folder.appendingPathComponent("index.html"))
        }
    }

    func rebuild() {
        renderers.forEach { $0.pause() }
        renderers.removeAll()
        windows.forEach { $0.close() }

        windows = NSScreen.screens.compactMap { screen in
            guard let r = makeRenderer() else { return nil }
            let w = WallpaperWindow(screen: screen)
            w.backgroundColor = .black
            r.setMaxFPS(effectiveFPS)       // add this line
            r.attach(to: w)
            if powerAllowsPlayback { r.play() }   // replaces the plain r.play()
            renderers.append(r)
            w.orderFrontRegardless()
            NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: w, queue: .main
            ) { [weak self] _ in
                self?.updatePlayback()
            }
            return w
        }
    }
    func updatePlayback() {
        let anyVisible = windows.contains { $0.occlusionState.contains(.visible) }
        let shouldPlay = anyVisible && powerAllowsPlayback
        renderers.forEach { shouldPlay ? $0.play() : $0.pause() }
    }
    
    @objc func addVideo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url,
              let item = library.importVideo(from: url) else { return }
        activate(item)
    }

    @objc func addWebFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.message = "Choose a folder that contains index.html"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let folder = panel.url else { return }

        guard FileManager.default.fileExists(atPath: folder.appendingPathComponent("index.html").path) else {
            let alert = NSAlert()
            alert.messageText = "No index.html found"
            alert.informativeText = "The folder needs an index.html at its top level."
            alert.runModal()
            return
        }
        guard let item = library.add(url: folder, kind: .web) else { return }
        activate(item)
    }

    func activate(_ item: WallpaperItem) {
        library.activeID = item.id
        rebuild()
        objectWillChange.send()      // refresh the menu checkmark
    }

    func remove(_ item: WallpaperItem) {
        library.remove(item)
        rebuild()
        objectWillChange.send()
    }
    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            do {
                if newValue {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
                print("LOGIN: failed:", error)
            }
            objectWillChange.send()   // refresh the menu checkmark
        }
    }
    private var rotationTimer: Timer?

    /// 0 means off
    var rotationMinutes: Int {
        get { UserDefaults.standard.integer(forKey: "rotationMinutes") }
        set {
            UserDefaults.standard.set(newValue, forKey: "rotationMinutes")
            updateRotation()
            objectWillChange.send()      // refresh the menu checkmark
        }
    }

    func updateRotation() {
        rotationTimer?.invalidate()
        rotationTimer = nil
        guard rotationMinutes > 0 else { return }

        rotationTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(rotationMinutes * 60),
                                             repeats: true) { [weak self] _ in
            self?.advance()
        }
    }

    func advance() {
        // Don't switch while the desktop is fully covered
        guard windows.contains(where: { $0.occlusionState.contains(.visible) }) else { return }

        let items = library.items
        guard items.count > 1 else { return }
        let current = items.firstIndex { $0.id == library.activeID } ?? -1
        activate(items[(current + 1) % items.count])
    }
    // MARK: - Power & frame rate

    var isOnBattery: Bool {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        guard let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return false }
        return (type as String) == kIOPSBatteryPowerValue
    }

    /// 0 = Auto
    var frameRateCap: Int {
        get { UserDefaults.standard.integer(forKey: "frameRateCap") }
        set {
            UserDefaults.standard.set(newValue, forKey: "frameRateCap")
            applyFPS()
            objectWillChange.send()
        }
    }

    var pauseOnBattery: Bool {
        get { UserDefaults.standard.bool(forKey: "pauseOnBattery") }
        set {
            UserDefaults.standard.set(newValue, forKey: "pauseOnBattery")
            updatePlayback()
            objectWillChange.send()
        }
    }

    var effectiveFPS: Int {
        let screenMax = NSScreen.main?.maximumFramesPerSecond ?? 60
        if frameRateCap > 0 { return min(frameRateCap, screenMax) }
        let saving = isOnBattery || ProcessInfo.processInfo.isLowPowerModeEnabled
        return saving ? 15 : min(30, screenMax)
    }

    var powerAllowsPlayback: Bool {
        if ProcessInfo.processInfo.isLowPowerModeEnabled { return false }
        if pauseOnBattery && isOnBattery { return false }
        return true
    }

    func applyFPS() {
        renderers.forEach { $0.setMaxFPS(effectiveFPS) }
    }

    func applyPower() {
        applyFPS()
        updatePlayback()
    }

    func watchPowerSource() {
        let ctx = Unmanaged.passUnretained(self).toOpaque()
        let source = IOPSNotificationCreateRunLoopSource({ ctx in
            guard let ctx else { return }
            let me = Unmanaged<AppDelegate>.fromOpaque(ctx).takeUnretainedValue()
            DispatchQueue.main.async { me.applyPower() }
        }, ctx).takeRetainedValue()
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    }
}
