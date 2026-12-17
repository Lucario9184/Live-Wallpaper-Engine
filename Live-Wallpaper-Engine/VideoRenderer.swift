//
//  VideoRenderer.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import AppKit
import AVFoundation

/// Plays a looping, muted video inside a wallpaper window.
final class VideoRenderer {
    // MARK: - Properties

    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private let playerLayer = AVPlayerLayer()

    // MARK: - Lifecycle

    /// Creates a looping player and keeps its looper alive for continuous playback.
    init(url: URL) {
        let item = AVPlayerItem(url: url)
        looper = AVPlayerLooper(player: player, templateItem: item)
        player.isMuted = true
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspectFill
    }

    // MARK: - Rendering

    /// Adds the video layer to the window and sizes it with the host view.
    func attach(to window: NSWindow) {
        let view = NSView(frame: window.contentView?.bounds ?? .zero)
        view.wantsLayer = true
        playerLayer.frame = view.bounds
        playerLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        view.layer?.addSublayer(playerLayer)
        window.contentView = view
    }

    /// Resumes video playback.
    func play() { player.play() }

    /// Pauses video playback.
    func pause() { player.pause() }
}
