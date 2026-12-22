//
//  WidgetArtworkWriter.swift
//  vivobody
//
//  Draws the images that belong to one person: the training print, the still
//  of the latest record, and the body as each planned workout trains it. Each file name carries what the image was drawn
//  from, so an unchanged print is not drawn again.
//

import Metal
import UIKit
import VivoKit

enum WidgetArtworkWriter {
    private nonisolated static let printPixels = 600

    /// Fills in the file names on `board` after the files exist. Returns false
    /// when a figure is missing and has to be drawn on a later publish.
    static func publish(
        for board: inout TrainingBoard, reports: SessionAnalytics.WidgetReports,
        templates: [WorkoutTemplate], latest: WorkoutSession?
    ) async -> Bool {
        guard let folder = WidgetArtwork.folder else { return true }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var keep: Set<String> = []

        if board.lifetime != nil {
            let print = reports.overview.trainingPrint
            let name = "print-\(TrainingPrint.artworkVersion)-\(print.seed)-\(print.grain)-\(reports.overview.totalSets)-\(print.records).png"
            let ink = print.ink(workouts: reports.overview.totalWorkouts, totalSets: reports.overview.totalSets)
            let ready = await store(name, in: folder) { Self.impression(ink, pixels: printPixels) }
            if ready {
                board.lifetime?.print = name
                keep.insert(name)
            }
        }
        if let catalogID = reports.record?.record.catalogID, let still = UIImage(named: "LibraryThumbnails/\(catalogID)") {
            let name = "still-\(catalogID).png"
            if await store(name, in: folder, data: { still.pngData() }) {
                board.record?.still = name
                keep.insert(name)
            }
        }
        var planned: [UUID: WidgetFigure] = [:]
        for template in templates where template.isScheduled && !template.orderedExercises.isEmpty {
            planned[template.id] = WidgetFigure(involvement: .init(contributions: template.orderedExercises.flatMap(\.muscleInvolvement.contributions)))
        }
        // Only today's workout is ever shown as done.
        let finished = latest.flatMap { session in
            Calendar.current.isDateInToday(session.date) ? WidgetFigure(involvement: .init(contributions: session.orderedExercises
                    .filter { $0.sets.contains(where: \.isCompleted) }.flatMap(\.muscleInvolvement.contributions))) : nil
        }
        let figures = Array(planned.values) + [finished].compactMap(\.self)
        // iOS rejects GPU work from the background.
        let drawn = await draw(figures, in: folder, mayRender: UIApplication.shared.applicationState != .background)
        guard !Task.isCancelled else { return false }
        for index in board.routines.indices {
            if let files = planned[board.routines[index].id]?.files, drawn.contains(files.portrait) {
                board.routines[index].figure = files
            }
        }
        if let files = finished?.files, let latest, drawn.contains(files.portrait) {
            board.finished = .init(date: latest.date, figure: files)
        }
        for files in figures.map(\.files) where drawn.contains(files.portrait) {
            keep.formUnion([files.portrait, files.close])
        }
        let stale = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in stale where !keep.contains(name) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
        return figures.allSatisfy { drawn.contains($0.files.portrait) }
    }

    /// The portrait names whose two images are on disk.
    private static func draw(_ figures: [WidgetFigure], in folder: URL, mayRender: Bool) async -> Set<String> {
        guard !figures.isEmpty else { return [] }
        let work = Task.detached(priority: .utility) {
            var drawn: Set<String> = []
            var studio: WidgetFigureStudio?
            for figure in figures {
                let files = figure.files
                let portrait = folder.appendingPathComponent(files.portrait)
                let close = folder.appendingPathComponent(files.close)
                if [portrait, close].allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) {
                    drawn.insert(files.portrait)
                    continue
                }
                guard mayRender, !Task.isCancelled else { continue }
                studio = studio ?? WidgetFigureStudio()
                guard let studio else { break }
                autoreleasepool {
                    guard let wide = figure.portrait(in: studio), let tight = figure.close(in: studio),
                          write(wide, to: portrait), write(tight, to: close) else { return }
                    drawn.insert(files.portrait)
                }
            }
            return drawn
        }
        return await withTaskCancellationHandler { await work.value } onCancel: { work.cancel() }
    }

    private nonisolated static func write(_ data: Data, to url: URL) -> Bool {
        // The widget can redraw while the phone is locked.
        (try? data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])) != nil
    }

    static func removeAll() {
        guard let folder = WidgetArtwork.folder else { return }
        try? FileManager.default.removeItem(at: folder)
    }

    private static func store(_ name: String, in folder: URL, data: @escaping @Sendable () -> Data?) async -> Bool {
        await Task.detached(priority: .utility) {
            let url = folder.appendingPathComponent(name)
            if FileManager.default.fileExists(atPath: url.path) {
                return true
            }
            guard let data = data() else { return false }
            return write(data, to: url)
        }.value
    }

    /// Runs the Me screen's print shader once into an image.
    private nonisolated static func impression(_ ink: TrainingPrint.Ink, pixels: Int) -> Data? {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: pixels, height: pixels, mipmapped: false)
        descriptor.usage = .shaderWrite
        descriptor.storageMode = .shared
        guard let device = MTLCreateSystemDefaultDevice(),
              let function = device.makeDefaultLibrary()?.makeFunction(name: "trainingImpressionImage"),
              let pipeline = try? device.makeComputePipelineState(function: function),
              let texture = device.makeTexture(descriptor: descriptor),
              let buffer = device.makeCommandQueue()?.makeCommandBuffer(),
              let encoder = buffer.makeComputeCommandEncoder() else { return nil }
        var ink = ink
        encoder.setComputePipelineState(pipeline)
        encoder.setTexture(texture, index: 0)
        encoder.setBytes(&ink, length: MemoryLayout<TrainingPrint.Ink>.stride, index: 0)
        let group = MTLSize(width: 8, height: 8, depth: 1)
        encoder.dispatchThreadgroups(MTLSize(width: (pixels + 7) / 8, height: (pixels + 7) / 8, depth: 1), threadsPerThreadgroup: group)
        encoder.endEncoding()
        buffer.commit()
        buffer.waitUntilCompleted()
        guard buffer.status == .completed else { return nil }

        let row = pixels * 4
        var bytes = [UInt8](repeating: 0, count: row * pixels)
        texture.getBytes(&bytes, bytesPerRow: row, from: MTLRegionMake2D(0, 0, pixels, pixels), mipmapLevel: 0)
        guard let provider = CGDataProvider(data: Data(bytes) as CFData), let space = CGColorSpace(name: CGColorSpace.sRGB),
              let image = CGImage(width: pixels, height: pixels, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: row, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: image).pngData()
    }
}
