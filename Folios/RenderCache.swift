import AppKit

enum RenderCache {
    private static let images = NSCache<NSString, NSImage>()
    private static let thumbs = NSCache<NSString, NSImage>()

    static func decodedImage(for src: String) -> NSImage? {
        let key = NSString(string: String(src.hashValue))
        if let cached = images.object(forKey: key) { return cached }
        guard let image = SlideRenderer.decodeImageUncached(src) else { return nil }
        images.setObject(image, forKey: key)
        return image
    }

    static func thumbnail(slideID: String, revision: Int, size: CGSize, render: () -> NSImage) -> NSImage {
        let key = NSString(string: "\(slideID)-\(revision)-\(Int(size.width))x\(Int(size.height))")
        if let cached = thumbs.object(forKey: key) { return cached }
        let image = render()
        thumbs.setObject(image, forKey: key)
        return image
    }

    static func invalidateThumbnails() {
        thumbs.removeAllObjects()
    }
}
