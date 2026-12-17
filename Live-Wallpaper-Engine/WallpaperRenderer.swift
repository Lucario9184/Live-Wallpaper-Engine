import AppKit

/// The rendering controls shared by video, web, and Metal wallpapers.
protocol WallpaperRenderer: AnyObject {
    // MARK: - Rendering

    /// Embeds the renderer in its screen's wallpaper window.
    func attach(to window: NSWindow)

    /// Starts or resumes rendering.
    func play()

    /// Stops rendering until playback is requested again.
    func pause()

    /// Applies a requested maximum frame rate when the renderer supports it.
    func setMaxFPS(_ fps: Int)
}

extension WallpaperRenderer {
    /// Leaves frame-rate handling to renderers without a configurable cap.
    func setMaxFPS(_ fps: Int) {}
}

/// Makes the video renderer conform using the shared playback interface.
extension VideoRenderer: WallpaperRenderer {}
