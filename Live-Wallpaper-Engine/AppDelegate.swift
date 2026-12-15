//
//  AppDelegate.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import Foundation
import AppKit
import UniformTypeIdentifiers

final class AppDelegate: NSObject, NSApplicationDelegate {
    var windows: [WallpaperWindow] = []
    var currentURL: URL?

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
    }

    var renderers: [WallpaperRenderer] = []
    enum Mode { case video, web, metal }
    var mode: Mode = .video
    
    func makeRenderer() -> WallpaperRenderer? {
        switch mode {
        case .metal:
            return MetalRenderer()
        case .web:
            return WebRenderer(html: demoHTML)
        case .video:
            guard let url = currentURL
                    ?? WallpaperStore.load()
                    ?? Bundle.main.url(forResource: "wallpaper", withExtension: "mp4") else {
                print("No wallpaper available")
                return nil
            }
            currentURL = url
            return VideoRenderer(url: url)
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
            r.attach(to: w)
            r.play()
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
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        let anyVisible = windows.contains { $0.occlusionState.contains(.visible) }
        let shouldPlay = anyVisible && !lowPower
        renderers.forEach { shouldPlay ? $0.play() : $0.pause() }
    }
    
    @objc func chooseVideo() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        NSApp.activate(ignoringOtherApps: true)

        if panel.runModal() == .OK, let url = panel.url {
            currentURL?.stopAccessingSecurityScopedResource()
            WallpaperStore.save(url)
            _ = url.startAccessingSecurityScopedResource()
            currentURL = url
            rebuild()
        }
    }
}
