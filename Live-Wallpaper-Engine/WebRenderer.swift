//
//  WebRenderer.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import AppKit
import WebKit

/// Hosts a web wallpaper and sends it playback and frame-rate events.
final class WebRenderer: WallpaperRenderer {
    // MARK: - Properties

    private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())

    // MARK: - Lifecycle

    /// Loads an HTML string, such as the built-in demo.
    init(html: String) {
        webView.loadHTMLString(html, baseURL: nil)
    }

    /// Loads a page while allowing it to read sibling files in its wallpaper folder.
    init(fileURL: URL) {
        webView.loadFileURL(fileURL, allowingReadAccessTo: fileURL.deletingLastPathComponent())
    }

    // MARK: - Rendering

    /// Embeds the web view in the window and resizes it with the window.
    func attach(to window: NSWindow) {
        webView.frame = window.contentView?.bounds ?? .zero
        webView.autoresizingMask = [.width, .height]
        window.contentView = webView
    }

    /// Tells the page to resume its own animation.
    func play() {
        webView.evaluateJavaScript("window.dispatchEvent(new Event('wallpaper-play'))")
    }

    /// Tells the page to pause its own animation.
    func pause() {
        webView.evaluateJavaScript("window.dispatchEvent(new Event('wallpaper-pause'))")
    }

    /// Publishes the requested cap for page scripts and notifies them of the change.
    ///
    /// WebKit does not expose a host-side frame-rate cap for page animation, so the page
    /// can only opt in by reading this value and managing its own animation loop.
    func setMaxFPS(_ fps: Int) {
        let js = "window.wallpaperMaxFPS = \(fps);"
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.addUserScript(WKUserScript(source: js,
                                              injectionTime: .atDocumentStart,
                                              forMainFrameOnly: true))
        webView.evaluateJavaScript(js + "window.dispatchEvent(new Event('wallpaper-fps'))")
    }
}
