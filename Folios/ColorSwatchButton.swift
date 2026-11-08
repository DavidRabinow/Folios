import SwiftUI
import AppKit

/// Google Slides–style color control: icon + colored underline, palette popover.
struct ColorSwatchButton: View {
    enum Kind {
        case fill, border, text

        var systemImage: String {
            switch self {
            case .fill: return "paintbrush.fill"
            case .border: return "pencil.tip"
            case .text: return "textformat"
            }
        }

        var help: String {
            switch self {
            case .fill: return "Fill color"
            case .border: return "Border color"
            case .text: return "Text color"
            }
        }
    }

    let kind: Kind
    @Binding var hex: String
    var onChange: (String) -> Void = { _ in }

    @State private var open = false

    private static let palette: [String] = [
        "#000000", "#434343", "#666666", "#999999", "#b7b7b7", "#cccccc", "#d9d9d9", "#efefef", "#f3f3f3", "#ffffff",
        "#980000", "#ff0000", "#ff9900", "#ffff00", "#00ff00", "#00ffff", "#4a86e8", "#0000ff", "#9900ff", "#ff00ff",
        "#e6b8af", "#f4cccc", "#fce5cd", "#fff2cc", "#d9ead3", "#d0e0e3", "#c9daf8", "#cfe2f3", "#d9d2e9", "#ead1dc",
        "#dd7e6b", "#ea9999", "#f9cb9c", "#ffe599", "#b6d7a8", "#a2c4c9", "#a4c2f4", "#9fc5e8", "#b4a7d6", "#d5a6bd",
        "#cc4125", "#e06666", "#f6b26b", "#ffd966", "#93c47d", "#76a5af", "#6d9eeb", "#6fa8dc", "#8e7cc3", "#c27ba0",
        "#a61c00", "#cc0000", "#e69138", "#f1c232", "#6aa84f", "#45818e", "#3c78d8", "#3d85c6", "#674ea7", "#a64d79",
        "#85200c", "#990000", "#b45f06", "#bf9000", "#38761d", "#134f5c", "#1155cc", "#0b5394", "#351c75", "#741b47",
        "#5b0f00", "#660000", "#783f04", "#7f6000", "#274e13", "#0c343d", "#1c4587", "#073763", "#20124d", "#4c1130"
    ]

    var body: some View {
        Button {
            open.toggle()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: kind.systemImage)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(SlidesChrome.ink)
                    .frame(height: 16)
                RoundedRectangle(cornerRadius: 1)
                    .fill(Color(nsColor: NSColor(hex: hex) ?? .black))
                    .frame(width: 18, height: 4)
                    .overlay(RoundedRectangle(cornerRadius: 1).stroke(SlidesChrome.line, lineWidth: 0.5))
            }
            .frame(width: 30, height: 30)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(kind.help)
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                Text(kind.help).font(.system(size: 12, weight: .semibold))
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(22), spacing: 4), count: 10), spacing: 4) {
                    ForEach(Self.palette, id: \.self) { swatch in
                        Button {
                            hex = swatch
                            onChange(swatch)
                            open = false
                        } label: {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color(nsColor: NSColor(hex: swatch) ?? .gray))
                                .frame(width: 22, height: 22)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 2)
                                        .stroke(swatch.lowercased() == hex.lowercased() ? SlidesChrome.blue : Color.black.opacity(0.15), lineWidth: swatch.lowercased() == hex.lowercased() ? 2 : 0.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                Divider()
                ColorPicker("Custom…", selection: Binding(
                    get: { Color(nsColor: NSColor(hex: hex) ?? .black) },
                    set: { color in
                        if let value = color.toHexString() {
                            hex = value
                            onChange(value)
                        }
                    }
                ), supportsOpacity: false)
                .labelsHidden()
            }
            .padding(12)
            .frame(width: 280)
        }
    }
}

private extension Color {
    func toHexString() -> String? {
        let ns = NSColor(self)
        guard let rgb = ns.usingColorSpace(.sRGB) else { return nil }
        let r = Int(round(rgb.redComponent * 255))
        let g = Int(round(rgb.greenComponent * 255))
        let b = Int(round(rgb.blueComponent * 255))
        return String(format: "#%02X%02X%02X", r, g, b)
    }
}
