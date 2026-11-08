import SwiftUI

struct PresentationView: View {
    @ObservedObject var document: FoliosDocument
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                let size = fit(in: geo.size)
                Image(nsImage: SlideRenderer.image(of: document.activeSlide, size: size))
                    .resizable()
                    .frame(width: size.width, height: size.height)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
            }
            VStack {
                Spacer()
                HStack(spacing: 16) {
                    Button("‹") { previous() }
                    Text("\(document.activeSlideIndex + 1) / \(document.deck.slides.count)")
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Button("›") { next() }
                    Button("Exit") { dismissPresentation() }
                }
                .buttonStyle(.borderedProminent)
                .padding()
            }
        }
        .onExitCommand { dismissPresentation() }
        .focusable()
        .onKeyPress(.leftArrow) { previous(); return .handled }
        .onKeyPress(.rightArrow) { next(); return .handled }
        .onKeyPress(.escape) { dismissPresentation(); return .handled }
        .onKeyPress(.space) { next(); return .handled }
        .frame(minWidth: 900, minHeight: 560)
    }

    private func fit(in size: CGSize) -> CGSize {
        let aspect = FoliosConstants.width / FoliosConstants.height
        if size.width / size.height > aspect {
            return CGSize(width: size.height * aspect, height: size.height)
        }
        return CGSize(width: size.width, height: size.width / aspect)
    }

    private func previous() {
        document.selectSlide(max(0, document.activeSlideIndex - 1))
    }

    private func next() {
        document.selectSlide(min(document.deck.slides.count - 1, document.activeSlideIndex + 1))
    }

    private func dismissPresentation() {
        document.isPresenting = false
        dismiss()
    }
}
