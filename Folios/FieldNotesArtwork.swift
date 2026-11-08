import Foundation

enum FieldNotesArtwork {
    static var svg: String {
        if let url = Bundle.main.url(forResource: "FieldNotesArt", withExtension: "svg"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        // Fallback identical to preview artwork when bundle lookup fails in tests.
        return "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 640 680\"><rect width=\"640\" height=\"680\" fill=\"#193f32\"/></svg>"
    }

    static var dataURL: String {
        let encoded = svg.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? svg
        return "data:image/svg+xml," + encoded
    }
}
