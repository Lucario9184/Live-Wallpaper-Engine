//
//  VideoRenderer.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import Foundation
import AppKit
import AVFoundation

final class VideoRenderer {
    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private let playerLayer = AVPlayerLayer()

    init(url: URL) {
        let item = AVPlayerItem(url: url)
        looper = AVPlayerLooper(player: player, templateItem: item)
        player.isMuted = true
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspectFill
    }

    func attach(to window: NSWindow) {
        let view = NSView(frame: window.contentView?.bounds ?? .zero)
        view.wantsLayer = true
        playerLayer.frame = view.bounds
        playerLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        view.layer?.addSublayer(playerLayer)
        window.contentView = view
    }

    func play() { player.play() }
    func pause() { player.pause() }
}
