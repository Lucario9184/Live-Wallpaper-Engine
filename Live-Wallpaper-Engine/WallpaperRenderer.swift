import AppKit

protocol WallpaperRenderer: AnyObject {
    func attach(to window: NSWindow)
    func play()
    func pause()
    func setMaxFPS(_ fps: Int)
}

extension WallpaperRenderer {
    func setMaxFPS(_ fps: Int) {}      // default: video ignores it
}

extension VideoRenderer: WallpaperRenderer {}
