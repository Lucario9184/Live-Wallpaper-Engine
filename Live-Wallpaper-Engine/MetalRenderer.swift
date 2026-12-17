import AppKit
import MetalKit

/// Values passed to the fragment shader for each frame.
struct Uniforms {
    var resolution: SIMD2<Float>
    var time: Float
}

/// Draws the built-in Metal wallpaper with an MTKView.
final class MetalRenderer: NSObject, WallpaperRenderer, MTKViewDelegate {
    // MARK: - Properties

    private let queue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState
    private let view: MTKView
    private var time: Float = 0

    // MARK: - Lifecycle

    /// Builds the Metal pipeline and configures the view for continuous drawing.
    ///
    /// The force unwraps intentionally fail at startup when the device, shader library,
    /// or command queue is unavailable; silently continuing would leave a blank wallpaper.
    override init() {
        let device = MTLCreateSystemDefaultDevice()!
        let library = device.makeDefaultLibrary()!

        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = library.makeFunction(name: "vs_main")
        desc.fragmentFunction = library.makeFunction(name: "fs_main")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm

        let v = MTKView(frame: .zero, device: device)
        v.colorPixelFormat = .bgra8Unorm
        v.preferredFramesPerSecond = 30

        queue = device.makeCommandQueue()!
        pipeline = try! device.makeRenderPipelineState(descriptor: desc)
        view = v
        super.init()
        view.delegate = self
    }

    // MARK: - Rendering

    /// Adds the Metal view to the window and resizes it with the window.
    func attach(to window: NSWindow) {
        view.frame = window.contentView?.bounds ?? .zero
        view.autoresizingMask = [.width, .height]
        window.contentView = view
    }

    /// Resumes drawing.
    func play() { view.isPaused = false }

    /// Pauses drawing.
    func pause() { view.isPaused = true }

    /// The renderer uses drawable-size updates directly and needs no extra state here.
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    /// Encodes one frame using the current shader uniforms.
    func draw(in view: MTKView) {
        guard let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let cmd = queue.makeCommandBuffer(),
              let enc = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }

        time += 1.0 / Float(view.preferredFramesPerSecond)
        var u = Uniforms(resolution: SIMD2(Float(view.drawableSize.width),
                                           Float(view.drawableSize.height)),
                         time: time)

        enc.setRenderPipelineState(pipeline)
        enc.setFragmentBytes(&u, length: MemoryLayout<Uniforms>.stride, index: 0)
        // The vertex shader expands one triangle beyond the viewport, avoiding seams between primitives.
        enc.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        enc.endEncoding()
        cmd.present(drawable)
        cmd.commit()
    }

    /// Updates the Metal view's preferred drawing rate.
    func setMaxFPS(_ fps: Int) {
        view.preferredFramesPerSecond = max(1, fps)
    }
}
