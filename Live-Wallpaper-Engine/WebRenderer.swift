//
//  WebRenderer.swift
//  MyApp
//
//  Created by Shobhit Soam on 15/12/26.
//

import Foundation
import AppKit
import WebKit

final class WebRenderer: WallpaperRenderer {
    private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())

    init(html: String) {
        webView.loadHTMLString(html, baseURL: nil)
    }

    init(fileURL: URL) {
        webView.loadFileURL(fileURL, allowingReadAccessTo: fileURL.deletingLastPathComponent())
    }

    func attach(to window: NSWindow) {
        webView.frame = window.contentView?.bounds ?? .zero
        webView.autoresizingMask = [.width, .height]
        window.contentView = webView
    }

    func play()  { webView.evaluateJavaScript("window.dispatchEvent(new Event('wallpaper-play'))") }
    func pause() { webView.evaluateJavaScript("window.dispatchEvent(new Event('wallpaper-pause'))") }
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
