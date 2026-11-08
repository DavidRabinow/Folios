import SwiftUI
import AppKit

/// Google Slides–matching chrome tokens (from dist/ preview + live Slides).
enum SlidesChrome {
    static let blue = Color(red: 0.102, green: 0.451, blue: 0.910) // #1a73e8
    static let softBlue = Color(red: 0.827, green: 0.890, blue: 0.992) // #d3e3fd
    static let toolOn = Color(red: 0.788, green: 0.867, blue: 0.988) // #c9ddfc
    static let toolOnInk = Color(red: 0.090, green: 0.306, blue: 0.651) // #174ea6
    static let ink = Color(red: 0.125, green: 0.129, blue: 0.141) // #202124
    static let mute = Color(red: 0.373, green: 0.388, blue: 0.412)
    static let toolbar = Color(red: 0.929, green: 0.949, blue: 0.980) // #edf2fa
    static let workspace = Color(red: 0.941, green: 0.949, blue: 0.961) // #f0f2f5
    static let film = Color(red: 0.980, green: 0.984, blue: 0.988) // #fafbfc
    static let line = Color(red: 0.890, green: 0.902, blue: 0.922)
    static let presentBorder = Color(red: 0.773, green: 0.792, blue: 0.820)
    static let primaryInk = Color(red: 0.067, green: 0.157, blue: 0.298) // #11284c
}

enum EditorTool: String, CaseIterable {
    case select, text, image, shape, line
}
