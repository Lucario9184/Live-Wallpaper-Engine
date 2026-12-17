//
//  WallpaperWindow.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import AppKit

/// A borderless, non-interactive window that hosts one screen's wallpaper.
final class WallpaperWindow: NSWindow {
    // MARK: - Lifecycle

    /// Positions the window over the desktop while keeping it below normal app windows.
    init(screen: NSScreen) {
        super.init(contentRect: screen.frame,
                   styleMask: .borderless,
                   backing: .buffered,
                   defer: false)
        // One level above desktopWindow keeps the wallpaper visible without covering app windows.
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) + 1)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        isOpaque = true
        hasShadow = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        setFrame(screen.frame, display: true)
    }
}
