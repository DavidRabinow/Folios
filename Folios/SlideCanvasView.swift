import SwiftUI
import AppKit

struct SlideCanvasView: NSViewRepresentable {
    @ObservedObject var document: FoliosDocument

    func makeNSView(context: Context) -> CanvasHostView {
        let view = CanvasHostView()
        view.document = document
        return view
    }

    func updateNSView(_ nsView: CanvasHostView, context: Context) {
        nsView.document = document
        nsView.needsDisplay = true
        nsView.layoutCanvas()
    }
}

final class CanvasHostView: NSView {
    weak var document: FoliosDocument?
    private let imageView = NSImageView()
    private var dragStart: CGPoint?
    private var originalFrames: [String: CGRect] = [:]

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        imageView.imageScaling = .scaleProportionallyDown
        imageView.wantsLayer = true
        imageView.layer?.shadowOpacity = 0.18
        imageView.layer?.shadowRadius = 12
        imageView.layer?.shadowOffset = CGSize(width: 0, height: -2)
        addSubview(imageView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isFlipped: Bool { true }

    override func layout() {
        super.layout()
        layoutCanvas()
    }

    func layoutCanvas() {
        guard let document else { return }
        let slideSize = canvasSize(in: bounds.size, zoom: document.zoomMode)
        imageView.frame = CGRect(
            x: (bounds.width - slideSize.width) / 2,
            y: (bounds.height - slideSize.height) / 2,
            width: slideSize.width,
            height: slideSize.height
        )
        let slide = document.activeSlide
        if document.selectedElementIDs.isEmpty {
            imageView.image = RenderCache.thumbnail(
                slideID: "canvas-\(slide.id)",
                revision: slide.contentToken,
                size: CGSize(width: slideSize.width.rounded(), height: slideSize.height.rounded())
            ) {
                SlideRenderer.image(of: slide, size: slideSize)
            }
        } else {
            imageView.image = SlideRenderer.image(
                of: slide,
                size: slideSize,
                selectedIDs: document.selectedElementIDs,
                showChrome: true
            )
        }
    }

    private func canvasSize(in available: CGSize, zoom: FoliosDocument.ZoomMode) -> CGSize {
        let aspect = FoliosConstants.width / FoliosConstants.height
        if let scale = zoom.scale {
            return CGSize(width: FoliosConstants.width * scale, height: FoliosConstants.height * scale)
        }
        let pad: CGFloat = 48
        let maxW = max(120, available.width - pad)
        let maxH = max(80, available.height - pad)
        if maxW / maxH > aspect {
            return CGSize(width: maxH * aspect, height: maxH)
        }
        return CGSize(width: maxW, height: maxW / aspect)
    }

    private func slidePoint(from viewPoint: CGPoint) -> CGPoint? {
        guard imageView.frame.contains(viewPoint) else { return nil }
        let local = CGPoint(x: viewPoint.x - imageView.frame.minX, y: viewPoint.y - imageView.frame.minY)
        let sx = FoliosConstants.width / imageView.frame.width
        let sy = FoliosConstants.height / imageView.frame.height
        return CGPoint(x: local.x * sx, y: local.y * sy)
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        guard let document, let point = slidePoint(from: convert(event.locationInWindow, from: nil)) else {
            document?.selectedElementIDs.removeAll()
            needsDisplay = true
            layoutCanvas()
            return
        }
        if let hit = document.activeSlide.elements.reversed().first(where: { $0.frame.contains(point) }) {
            if !event.modifierFlags.contains(.shift) {
                document.selectedElementIDs = [hit.id]
            } else {
                if document.selectedElementIDs.contains(hit.id) {
                    document.selectedElementIDs.remove(hit.id)
                } else {
                    document.selectedElementIDs.insert(hit.id)
                }
            }
            dragStart = point
            originalFrames = Dictionary(uniqueKeysWithValues: document.activeSlide.elements
                .filter { document.selectedElementIDs.contains($0.id) }
                .map { ($0.id, $0.frame) })
        } else {
            document.selectedElementIDs.removeAll()
            dragStart = nil
            originalFrames = [:]
        }
        layoutCanvas()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let document, let start = dragStart, let point = slidePoint(from: convert(event.locationInWindow, from: nil)) else { return }
        let dx = point.x - start.x
        let dy = point.y - start.y
        for id in document.selectedElementIDs {
            guard let original = originalFrames[id] else { continue }
            document.updateElement(id) {
                $0.x = original.origin.x + dx
                $0.y = original.origin.y + dy
            }
        }
        layoutCanvas()
    }

    override func mouseUp(with event: NSEvent) {
        dragStart = nil
        originalFrames = [:]
    }

    override func keyDown(with event: NSEvent) {
        guard let document else { return }
        let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
        switch event.keyCode {
        case 51, 117: // delete / forward delete
            document.deleteSelected()
        case 123: nudge(dx: -step, dy: 0)
        case 124: nudge(dx: step, dy: 0)
        case 126: nudge(dx: 0, dy: -step)
        case 125: nudge(dx: 0, dy: step)
        default:
            super.keyDown(with: event)
        }
        layoutCanvas()
    }

    private func nudge(dx: CGFloat, dy: CGFloat) {
        guard let document else { return }
        for id in document.selectedElementIDs {
            document.updateElement(id) {
                $0.x += dx
                $0.y += dy
            }
        }
    }

    override var acceptsFirstResponder: Bool { true }
}
