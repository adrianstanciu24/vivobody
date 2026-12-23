//
//  ThermalViewport.swift
//  vivobody
//
//  Present the live SceneKit surface with its surrounding SwiftUI content
//  instead of waiting for SCNView's first display tick.
//

import MetalKit
import Observation
import SceneKit

@MainActor
@Observable
final class TodaySculpture {
    private(set) var scene: SCNScene?
    var didPresent = false
    var lastFocus: ThermalFocus?
    private var preparing = false

    func prepare() {
        guard scene == nil, !preparing else { return }
        preparing = true
        Task.detached(priority: .userInitiated) { [weak self] in
            let scene = await BodyModelScene.prepareThermalScene()
            await self?.install(scene)
        }
    }

    private func install(_ scene: sending SCNScene?) {
        self.scene = scene
        preparing = false
    }
}

/// The workout pager and its scrolling receipt take turns displaying one
/// scene. Keep the last camera mark across the change of viewport.
@MainActor
final class WorkoutSculpture {
    lazy var scene = BodyModelScene.make(thermal: true)
    var lastFocus: ThermalFocus?
    var didReveal = false
}

final class ThermalViewport: MTKView {
    let renderer: SCNRenderer
    var onFirstPresentation: (@MainActor @Sendable () -> Void)?
    private let queue: MTLCommandQueue?
    private var presentedSize: CGSize = .zero

    private let playback: Bool

    init(scene: SCNScene?, playback: Bool = false) {
        self.playback = playback
        let device = MTLCreateSystemDefaultDevice()
        renderer = SCNRenderer(device: device, options: nil)
        queue = device?.makeCommandQueue()
        super.init(frame: .zero, device: device)
        isPaused = true
        enableSetNeedsDisplay = true
        isOpaque = false
        clearColor = MTLClearColorMake(0, 0, 0, 0)
        colorPixelFormat = .bgra8Unorm_srgb
        depthStencilPixelFormat = .depth32Float_stencil8
        clearDepth = renderer.usesReverseZ ? 0 : 1
        // Simulator Metal can support 4× without exposing 2×.
        sampleCount = playback && device?.supportsTextureSampleCount(2) == true ? 2 : 4
        if playback {
            autoResizeDrawable = false
            #if !targetEnvironment(simulator)
                depthStencilStorageMode = .memoryless
            #endif
        }
        renderer.autoenablesDefaultLighting = false
        renderer.scene = scene
        renderer.pointOfView = scene?.rootNode.childNodes.first { $0.camera != nil }
    }

    @available(*, unavailable)
    required init(coder _: NSCoder) {
        fatalError()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        presentedSize = .zero
        if window != nil {
            setNeedsDisplay()
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if playback, !bounds.isEmpty {
            // Bound playback render targets on 3x displays. Anatomy zoom
            // keeps the native drawable and the higher sample count.
            let scale = min(2, traitCollection.displayScale)
            let size = CGSize(width: ceil(bounds.width * scale), height: ceil(bounds.height * scale))
            if drawableSize != size {
                drawableSize = size
            }
        }
        if presentedSize != drawableSize {
            setNeedsDisplay()
        }
    }

    override func draw(_: CGRect) {
        guard window != nil, !bounds.isEmpty, drawableSize.width > 0, drawableSize.height > 0 else { return }
        let firstFrame = presentedSize != drawableSize
        presentsWithTransaction = firstFrame
        guard let buffer = queue?.makeCommandBuffer(), let pass = currentRenderPassDescriptor,
              let drawable = currentDrawable else { return }
        renderer.render(atTime: CACurrentMediaTime(), viewport: CGRect(origin: .zero, size: drawableSize),
                        commandBuffer: buffer, passDescriptor: pass)
        if firstFrame {
            // Transactional presentation must be submitted on the UI thread
            // after scheduling, not by the command buffer's completion handler.
            if let onFirstPresentation {
                self.onFirstPresentation = nil
                buffer.addCompletedHandler { _ in
                    Task { @MainActor in onFirstPresentation() }
                }
            }
            buffer.commit()
            buffer.waitUntilScheduled()
            drawable.present()
            presentedSize = drawableSize
        } else {
            buffer.present(drawable)
            buffer.commit()
        }
    }

    func pick(at location: CGPoint) -> SCNHitTestResult? {
        guard !bounds.isEmpty else { return nil }
        // SCNRenderer uses bottom-left pixels, UIKit uses top-left points.
        let pixel = CGPoint(x: (location.x - bounds.minX) * drawableSize.width / bounds.width,
                            y: (bounds.maxY - location.y) * drawableSize.height / bounds.height)
        return renderer.hitTest(pixel, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first
    }
}
