import ServiceManagement
import AppKit
import UniformTypeIdentifiers
import Combine
import IOKit.ps

/// Owns the wallpaper windows and coordinates rendering, library actions, rotation, and power handling.
final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    // MARK: - Properties

    var windows: [WallpaperWindow] = []
    let library = WallpaperLibrary()
    var accessedURL: URL? // Currently open security-scoped URL.
    var renderers: [WallpaperRenderer] = []
    private var rotationTimer: Timer?
    private var windowObservers: [NSObjectProtocol] = []

    // MARK: - Lifecycle

    /// Creates the wallpaper windows and begins observing display and power changes.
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

    // MARK: - Rendering

    /// Creates the renderer for the active item, or the built-in demo when none is selected.
    func makeRenderer() -> WallpaperRenderer? {
        guard let item = library.active else {
            return WebRenderer(html: demoHTML)
        }

        // Each call stops the previous scope before resolving the selected item. Resolving a video
        // or web item starts access again, leaving its URL active for the renderer.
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

    /// Rebuilds one wallpaper window and renderer for each connected screen.
    func rebuild() {
        windowObservers.forEach(NotificationCenter.default.removeObserver)
        windowObservers.removeAll()

        renderers.forEach { $0.pause() }
        renderers.removeAll()
        windows.forEach { $0.close() }

        windows = NSScreen.screens.compactMap { screen in
            guard let renderer = makeRenderer() else { return nil }
            let window = WallpaperWindow(screen: screen)
            window.backgroundColor = .black
            renderer.setMaxFPS(effectiveFPS)
            renderer.attach(to: window)
            if powerAllowsPlayback { renderer.play() }
            renderers.append(renderer)
            window.orderFrontRegardless()
            let observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didChangeOcclusionStateNotification,
                object: window, queue: .main
            ) { [weak self] _ in
                self?.updatePlayback()
            }
            windowObservers.append(observer)
            return window
        }
    }

    /// Plays renderers only while at least one wallpaper window is visible and power settings allow it.
    func updatePlayback() {
        let anyVisible = windows.contains { $0.occlusionState.contains(.visible) }
        let shouldPlay = anyVisible && powerAllowsPlayback
        renderers.forEach { shouldPlay ? $0.play() : $0.pause() }
    }

    // MARK: - Library actions

    /// Imports a video selected in the system file picker and activates it.
    @objc func addVideo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url,
              let item = library.importVideo(from: url) else { return }
        activate(item)
    }

    /// Adds a folder containing a top-level index.html file and activates it.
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

    /// Selects an item, rebuilds its windows, and refreshes the menu selection.
    func activate(_ item: WallpaperItem) {
        library.activeID = item.id
        rebuild()
        objectWillChange.send()
    }

    /// Removes an item and refreshes the wallpaper windows and menu.
    func remove(_ item: WallpaperItem) {
        library.remove(item)
        rebuild()
        objectWillChange.send()
    }

    /// Reports whether the app is registered to launch at login and updates that registration.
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
            objectWillChange.send()
        }
    }

    // MARK: - Rotation

    /// The saved interval in minutes; zero disables rotation.
    var rotationMinutes: Int {
        get { UserDefaults.standard.integer(forKey: "rotationMinutes") }
        set {
            UserDefaults.standard.set(newValue, forKey: "rotationMinutes")
            updateRotation()
            objectWillChange.send()
        }
    }

    /// Restarts the rotation timer using the currently saved interval.
    func updateRotation() {
        rotationTimer?.invalidate()
        rotationTimer = nil
        guard rotationMinutes > 0 else { return }

        rotationTimer = Timer.scheduledTimer(withTimeInterval: TimeInterval(rotationMinutes * 60),
                                             repeats: true) { [weak self] _ in
            self?.advance()
        }
    }

    /// Advances to the next item only while some part of the desktop remains visible.
    func advance() {
        // Don't switch while the desktop is fully covered.
        guard windows.contains(where: { $0.occlusionState.contains(.visible) }) else { return }

        let items = library.items
        guard items.count > 1 else { return }
        let current = items.firstIndex { $0.id == library.activeID } ?? -1
        activate(items[(current + 1) % items.count])
    }

    // MARK: - Power & frame rate

    /// Reports whether the current power source is battery.
    var isOnBattery: Bool {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        guard let type = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue() else { return false }
        return (type as String) == kIOPSBatteryPowerValue
    }

    /// The saved frame-rate cap; zero selects the automatic value.
    var frameRateCap: Int {
        get { UserDefaults.standard.integer(forKey: "frameRateCap") }
        set {
            UserDefaults.standard.set(newValue, forKey: "frameRateCap")
            applyFPS()
            objectWillChange.send()
        }
    }

    /// Whether playback should pause when the Mac runs on battery.
    var pauseOnBattery: Bool {
        get { UserDefaults.standard.bool(forKey: "pauseOnBattery") }
        set {
            UserDefaults.standard.set(newValue, forKey: "pauseOnBattery")
            updatePlayback()
            objectWillChange.send()
        }
    }

    /// Chooses the renderer frame rate from the saved cap, display, and power state.
    var effectiveFPS: Int {
        let screenMax = NSScreen.main?.maximumFramesPerSecond ?? 60
        if frameRateCap > 0 { return min(frameRateCap, screenMax) }
        let saving = isOnBattery || ProcessInfo.processInfo.isLowPowerModeEnabled
        return saving ? 15 : min(30, screenMax)
    }

    /// Reports whether current power settings allow wallpaper playback.
    var powerAllowsPlayback: Bool {
        if ProcessInfo.processInfo.isLowPowerModeEnabled { return false }
        if pauseOnBattery && isOnBattery { return false }
        return true
    }

    /// Applies the current frame-rate choice to every renderer.
    func applyFPS() {
        renderers.forEach { $0.setMaxFPS(effectiveFPS) }
    }

    /// Refreshes both the frame rate and playback state after a power-source change.
    func applyPower() {
        applyFPS()
        updatePlayback()
    }

    /// Registers a run-loop callback so power-source changes update playback and frame rate.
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
