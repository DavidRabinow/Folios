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
        nsView.syncFromDocument()
    }
}

final class CanvasHostView: NSView, NSTextViewDelegate {
    weak var document: FoliosDocument? {
        didSet { syncFromDocument() }
    }

    private let imageView = NSImageView()
    private var textEditor: NSTextView?
    private var textScroll: NSScrollView?
    private var editingElementID: String?

    private enum DragMode {
        case move
        case resize(Handle)
    }

    private enum Handle: CaseIterable {
        case nw, n, ne, e, se, s, sw, w

        var cursor: NSCursor {
            switch self {
            case .n, .s: return .resizeUpDown
            case .e, .w: return .resizeLeftRight
            case .nw, .se: return .crosshair
            case .ne, .sw: return .crosshair
            }
        }
    }

    private var dragMode: DragMode?
    private var dragStart: CGPoint?
    private var originalFrames: [String: CGRect] = [:]
    private var lastClickTime: TimeInterval = 0
    private var lastClickID: String?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor(calibratedWhite: 0.93, alpha: 1).cgColor
        // Exact 1:1 point mapping — Retina density comes from the bitmap scale, not NSImageView stretch.
        imageView.imageScaling = .scaleAxesIndependently
        imageView.imageAlignment = .alignCenter
        imageView.wantsLayer = true
        imageView.layer?.magnificationFilter = .linear
        imageView.layer?.minificationFilter = .linear
        imageView.layer?.shadowOpacity = 0.16
        imageView.layer?.shadowRadius = 10
        imageView.layer?.shadowOffset = CGSize(width: 0, height: -2)
        imageView.layer?.shadowColor = NSColor.black.withAlphaComponent(0.22).cgColor
        addSubview(imageView)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override func layout() {
        super.layout()
        layoutCanvas()
        repositionTextEditor()
    }

    func syncFromDocument() {
        if let editingElementID,
           document?.selectedElementIDs != [editingElementID] ||
            document?.activeSlide.elements.contains(where: { $0.id == editingElementID }) != true {
            commitTextEdit()
        }
        layoutCanvas()
        repositionTextEditor()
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
        let editing = editingElementID
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        imageView.image = SlideRenderer.image(
            of: slide,
            size: slideSize,
            selectedIDs: document.selectedElementIDs,
            showChrome: true,
            hiddenIDs: editing.map { Set([$0]) } ?? [],
            scale: scale
        )
    }

    private func canvasSize(in available: CGSize, zoom: FoliosDocument.ZoomMode) -> CGSize {
        let aspect = FoliosConstants.width / FoliosConstants.height
        if let scale = zoom.scale {
            return CGSize(width: FoliosConstants.width * scale, height: FoliosConstants.height * scale)
        }
        // Tight padding so imported decks fill the stage (Google Slides–like fit).
        let pad: CGFloat = 24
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

    private func viewRect(for slideRect: CGRect) -> CGRect {
        let sx = imageView.frame.width / FoliosConstants.width
        let sy = imageView.frame.height / FoliosConstants.height
        return CGRect(
            x: imageView.frame.minX + slideRect.minX * sx,
            y: imageView.frame.minY + slideRect.minY * sy,
            width: slideRect.width * sx,
            height: slideRect.height * sy
        )
    }

    private func handleHit(at point: CGPoint, frame: CGRect) -> Handle? {
        let handleSize: CGFloat = 10
        let inset = handleSize / 2
        let points: [(Handle, CGPoint)] = [
            (.nw, CGPoint(x: frame.minX, y: frame.minY)),
            (.n, CGPoint(x: frame.midX, y: frame.minY)),
            (.ne, CGPoint(x: frame.maxX, y: frame.minY)),
            (.e, CGPoint(x: frame.maxX, y: frame.midY)),
            (.se, CGPoint(x: frame.maxX, y: frame.maxY)),
            (.s, CGPoint(x: frame.midX, y: frame.maxY)),
            (.sw, CGPoint(x: frame.minX, y: frame.maxY)),
            (.w, CGPoint(x: frame.minX, y: frame.midY))
        ]
        for (handle, hp) in points {
            let hit = CGRect(x: hp.x - inset, y: hp.y - inset, width: handleSize, height: handleSize)
            if hit.contains(point) { return handle }
        }
        return nil
    }

    // MARK: - Mouse

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        guard let document else { return }
        let viewPoint = convert(event.locationInWindow, from: nil)

        if editingElementID != nil {
            if let point = slidePoint(from: viewPoint),
               let id = editingElementID,
               let element = document.activeSlide.elements.first(where: { $0.id == id }),
               element.frame.contains(point) {
                return
            }
            commitTextEdit()
        }

        guard let point = slidePoint(from: viewPoint) else {
            document.selectedElementIDs.removeAll()
            layoutCanvas()
            return
        }

        if document.selectedElementIDs.count == 1,
           let id = document.selectedElementIDs.first,
           let selected = document.activeSlide.elements.first(where: { $0.id == id }),
           let handle = handleHit(at: point, frame: selected.frame) {
            dragMode = .resize(handle)
            dragStart = point
            originalFrames = [id: selected.frame]
            return
        }

        if let hit = document.activeSlide.elements.reversed().first(where: { $0.frame.contains(point) }) {
            let now = event.timestamp
            let isDouble = (now - lastClickTime) < 0.35 && lastClickID == hit.id && !event.modifierFlags.contains(.shift)
            lastClickTime = now
            lastClickID = hit.id

            if document.formatPaintStyle != nil, !event.modifierFlags.contains(.shift) {
                document.applyFormatPaint(to: hit.id)
                document.selectedElementIDs = [hit.id]
                layoutCanvas()
                return
            }

            if !event.modifierFlags.contains(.shift) {
                document.selectedElementIDs = [hit.id]
            } else {
                if document.selectedElementIDs.contains(hit.id) {
                    document.selectedElementIDs.remove(hit.id)
                } else {
                    document.selectedElementIDs.insert(hit.id)
                }
            }

            if isDouble, hit.kind == .text {
                beginTextEdit(hit)
                return
            }

            dragMode = .move
            dragStart = point
            originalFrames = Dictionary(uniqueKeysWithValues: document.activeSlide.elements
                .filter { document.selectedElementIDs.contains($0.id) }
                .map { ($0.id, $0.frame) })
        } else {
            document.selectedElementIDs.removeAll()
            dragMode = nil
            dragStart = nil
            originalFrames = [:]
            lastClickID = nil
        }
        layoutCanvas()
    }

    override func mouseDragged(with event: NSEvent) {
        guard let document, let start = dragStart, let point = slidePoint(from: convert(event.locationInWindow, from: nil)),
              let mode = dragMode else { return }
        let dx = point.x - start.x
        let dy = point.y - start.y

        switch mode {
        case .move:
            for id in document.selectedElementIDs {
                guard let original = originalFrames[id] else { continue }
                document.updateElement(id, registerUndo: false) {
                    $0.x = original.origin.x + dx
                    $0.y = original.origin.y + dy
                }
            }
        case .resize(let handle):
            guard let id = document.selectedElementIDs.first, let original = originalFrames[id] else { return }
            var frame = original
            applyResize(handle: handle, dx: dx, dy: dy, to: &frame)
            frame.size.width = max(20, frame.size.width)
            frame.size.height = max(20, frame.size.height)
            document.updateElement(id, registerUndo: false) {
                $0.x = frame.origin.x
                $0.y = frame.origin.y
                $0.w = frame.size.width
                $0.h = frame.size.height
            }
        }
        layoutCanvas()
    }

    override func mouseUp(with event: NSEvent) {
        if dragMode != nil, let document, !originalFrames.isEmpty {
            document.registerGeometryUndo(previous: originalFrames)
        }
        dragMode = nil
        dragStart = nil
        originalFrames = [:]
    }

    private func applyResize(handle: Handle, dx: CGFloat, dy: CGFloat, to frame: inout CGRect) {
        switch handle {
        case .nw:
            frame.origin.x += dx
            frame.origin.y += dy
            frame.size.width -= dx
            frame.size.height -= dy
        case .n:
            frame.origin.y += dy
            frame.size.height -= dy
        case .ne:
            frame.origin.y += dy
            frame.size.width += dx
            frame.size.height -= dy
        case .e:
            frame.size.width += dx
        case .se:
            frame.size.width += dx
            frame.size.height += dy
        case .s:
            frame.size.height += dy
        case .sw:
            frame.origin.x += dx
            frame.size.width -= dx
            frame.size.height += dy
        case .w:
            frame.origin.x += dx
            frame.size.width -= dx
        }
    }

    override func keyDown(with event: NSEvent) {
        if editingElementID != nil {
            super.keyDown(with: event)
            return
        }
        guard let document else { return }
        let step: CGFloat = event.modifierFlags.contains(.shift) ? 10 : 1
        switch event.keyCode {
        case 51, 117:
            document.deleteSelected()
        case 123: nudge(dx: -step, dy: 0)
        case 124: nudge(dx: step, dy: 0)
        case 126: nudge(dx: 0, dy: -step)
        case 125: nudge(dx: 0, dy: step)
        case 36: // return → edit selected text
            if document.selectedElementIDs.count == 1,
               let id = document.selectedElementIDs.first,
               let el = document.activeSlide.elements.first(where: { $0.id == id }),
               el.kind == .text {
                beginTextEdit(el)
            }
        case 53: // escape
            document.selectedElementIDs.removeAll()
            layoutCanvas()
        default:
            super.keyDown(with: event)
        }
        layoutCanvas()
    }

    private func nudge(dx: CGFloat, dy: CGFloat) {
        guard let document else { return }
        var previous: [String: CGRect] = [:]
        for id in document.selectedElementIDs {
            if let el = document.activeSlide.elements.first(where: { $0.id == id }) {
                previous[id] = el.frame
            }
            document.updateElement(id, registerUndo: false) {
                $0.x += dx
                $0.y += dy
            }
        }
        document.registerGeometryUndo(previous: previous)
    }

    // MARK: - In-place text editing

    private func beginTextEdit(_ element: FoliosElement) {
        commitTextEdit()
        guard let document else { return }
        document.selectedElementIDs = [element.id]
        editingElementID = element.id

        let scroll = NSScrollView(frame: .zero)
        scroll.hasVerticalScroller = false
        scroll.hasHorizontalScroller = false
        scroll.drawsBackground = false
        scroll.borderType = .noBorder

        let tv = NSTextView(frame: .zero)
        tv.isRichText = false
        tv.allowsUndo = true
        tv.drawsBackground = true
        tv.backgroundColor = NSColor.white.withAlphaComponent(0.92)
        tv.textContainerInset = NSSize(width: 4, height: 4)
        tv.isVerticallyResizable = true
        tv.isHorizontallyResizable = false
        tv.textContainer?.widthTracksTextView = true
        tv.delegate = self
        tv.string = element.text
        tv.font = NSFont(name: element.font, size: max(8, element.size * (imageView.frame.width / FoliosConstants.width)))
            ?? .systemFont(ofSize: max(8, element.size * (imageView.frame.width / FoliosConstants.width)))
        tv.textColor = NSColor(hex: element.color) ?? .black
        tv.alignment = {
            switch element.align {
            case .left: return .left
            case .center: return .center
            case .right: return .right
            case .justify: return .justified
            }
        }()

        scroll.documentView = tv
        addSubview(scroll)
        textScroll = scroll
        textEditor = tv
        layoutCanvas()
        repositionTextEditor()
        window?.makeFirstResponder(tv)
    }

    private func repositionTextEditor() {
        guard let id = editingElementID,
              let document,
              let element = document.activeSlide.elements.first(where: { $0.id == id }),
              let scroll = textScroll else { return }
        scroll.frame = viewRect(for: element.frame).insetBy(dx: -2, dy: -2)
        textEditor?.frame = CGRect(origin: .zero, size: scroll.contentSize)
    }

    private func commitTextEdit() {
        guard let id = editingElementID, let tv = textEditor, let document else {
            tearDownTextEditor()
            return
        }
        let text = tv.string
        document.updateElement(id) { $0.text = text }
        tearDownTextEditor()
        layoutCanvas()
    }

    private func tearDownTextEditor() {
        textScroll?.removeFromSuperview()
        textScroll = nil
        textEditor = nil
        editingElementID = nil
    }

    func textDidEndEditing(_ notification: Notification) {
        commitTextEdit()
        window?.makeFirstResponder(self)
    }
}
