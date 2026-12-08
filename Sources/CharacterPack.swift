import AppKit
import ImageIO

enum CharacterPack {
  static let keys = PetState.stages.map(\.asset) + Branch.all.map(\.id)
  static var pictures: [String: CGImage] = [:]
  static let directory = FileManager.default.urls(
    for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(
      "MilkFrog/Packs")
  static func load(_ url: URL) -> CGImage? {
    guard let s = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateThumbnailAtIndex(
      s, 0,
      [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 768,
      ] as CFDictionary)
  }
  static func loadBuiltIns() {
    pictures.removeAll()
    for key in keys {
      if let base = Bundle.main.url(forResource: key, withExtension: "png") {
        pictures[key] = load(base)
      }
    }
  }
  private static let archiveCache = NSCache<NSString, NSImage>()
  static func historical(_ key: String, pack: String?) -> CGImage? {
    guard keys.contains(key) else { return nil }
    let id = ((pack ?? "builtin") + "/" + key) as NSString
    if let cached = archiveCache.object(forKey: id) { return cached.cgImage(forProposedRect: nil, context: nil, hints: nil) }
    var original: CGImage?
    if let pack, UUID(uuidString: pack) != nil {
      original = load(directory.appendingPathComponent(pack).appendingPathComponent(key + ".png"))
    }
    let image = original ?? Bundle.main.url(forResource: key, withExtension: "png").flatMap(load)
    if let image { archiveCache.setObject(NSImage(cgImage: image, size: .zero), forKey: id) }
    return image
  }
}
