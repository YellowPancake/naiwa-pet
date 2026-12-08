import AppKit

import ImageIO

/// Draws the approved stage artwork into an unflipped AppKit context.
enum FrogArt {
    private typealias Point = CGPoint
    private typealias Path = NSBezierPath

    private static let ink = color(0x1D3649)
    private static let pearl = color(0xFFF9E9)
    private static let orange = color(0xF5A551)
    private static let jade = color(0x78BFAA)

    private static func color(_ rgb: Int, _ alpha: CGFloat = 1) -> NSColor {
        NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: alpha)
    }

    private static func shape(_ start: Point, closed: Bool = true, _ lines: (Path) -> Void) -> Path {
        let path = Path()
        path.move(to: start)
        lines(path)
        if closed { path.close() }
        return path
    }

    private static func fill(_ path: Path, _ base: NSColor, to end: NSColor? = nil) {
        base.setFill()
        path.fill()
        if let end, let gradient = NSGradient(starting: base, ending: end) {
            gradient.draw(in: path, angle: 75)
        }
    }

    private static func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: NSColor) {
        fill(Path(ovalIn: CGRect(x: x, y: y, width: w, height: h)), color)
    }

    // Cubics are expressed in the same top-down canvas as the source illustration.
    private static func curve(_ p: Path, _ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat,
                              _ x: CGFloat, _ y: CGFloat) {
        p.curve(to: Point(x: x, y: y), controlPoint1: Point(x: x1, y: y1), controlPoint2: Point(x: x2, y: y2))
    }

    private static func at(_ x: CGFloat, _ y: CGFloat, _ draw: () -> Void) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        cg.saveGState()
        cg.translateBy(x: x, y: y)
        draw()
        cg.restoreGState()
    }

    static func draw(in rect: CGRect, stage: Int, skin: String? = nil, time: Double, action: String) -> CGRect {
        guard let cg = NSGraphicsContext.current?.cgContext else { return .zero }
        let viewTransform = cg.ctm
        let key = skin ?? PetState.stages[stage].asset
        guard let image = CharacterPack.pictures[key+"-"+action] ?? CharacterPack.pictures[key] else { return .zero }
        let scale = min(rect.width / 208, rect.height / 200)
        let maxHeight = CGFloat(126 + 12 * stage)
        let maxWidth = CGFloat(155 + 12 * stage)
        let fit = min(maxWidth / CGFloat(image.width), maxHeight / CGFloat(image.height))
        let w = CGFloat(image.width) * fit, h = CGFloat(image.height) * fit
        let bounce = (action == "play" || action == "evolve") ? 10 * abs(sin(time * 5)) : 0
        let hover = stage == 1 ? 3 + 2 * sin(time * 2) : 0
        cg.saveGState()
        defer { cg.restoreGState() }
        cg.translateBy(x: rect.midX, y: rect.minY + 6 * scale)
        cg.scaleBy(x: scale, y: scale)
        oval(-w * 0.32, 0, w * 0.64, 7, color(0x193342, 0.12))
        cg.translateBy(x: 0, y: 4 + bounce + hover)
        cg.saveGState()
        let stretch = 0.012 * sin(time * 2.2) + (action == "feed" ? 0.025 * sin(time * 9) : 0)
        cg.scaleBy(x: 1 - stretch / 2, y: 1 + stretch)
        if action == "play" {
            switch skin {
            case "rabbit": cg.translateBy(x:0,y:abs(sin(time * 6)) * 14)
            case "dog": cg.rotate(by:sin(time * 12) * 0.065)
            case "chicken": cg.rotate(by:abs(sin(time * 8)) * 0.17)
            case "fish": cg.translateBy(x:sin(time * 5) * 11,y:cos(time * 5) * 3)
            case "mouse": cg.rotate(by:sin(time * 8) * 0.09)
            default: break
            }
        }
        if action == "throw" { cg.rotate(by:sin(time*10)*0.3) }
        if action == "pet" { cg.rotate(by: sin(time * 6) * 0.055) }
        cg.interpolationQuality = .high
        let sprite = CGRect(x: -w / 2, y: 0, width: w, height: h)
        let drawnFrame = sprite.applying(cg.ctm.concatenating(viewTransform.inverted()))
        cg.draw(image, in: sprite)
        cg.restoreGState()

        // Draw the existing care props in their top-down illustration coordinates.
        cg.scaleBy(x: 1, y: -1)
        switch action {
        case "trip":
            let badge = action == "trip" ? "🎒" : "💤"
            cg.saveGState()
            cg.scaleBy(x:1,y:-1)
            (badge as NSString).draw(at:CGPoint(x:min(50,w/3),y:h*0.66),withAttributes:[.font:NSFont.systemFont(ofSize:21)])
            cg.restoreGState()
        case "feed":
            let faceX: CGFloat = (stage == 1 || stage == 2 || stage == 3) ? w * 0.19 : 0
            let mouthY = h * [0.72, 0.61, 0.62, 0.78, 0.87][stage]
            at(faceX + 14 + 9 * cos(time * 5), -mouthY + 2) { fish() }
        case "play":
            let phase = time * 3.6
            at(65 + 15 * cos(phase), -32 - abs(sin(phase)) * 64) { ball(angle: phase) }
        case "pet":
            at(min(w / 2, 58), -h + 2 * sin(time * 3)) { heart() }
        case "evolve":
            for (i, x) in [-63.0, 36.0, 62.0].enumerated() {
                star(x: x, y: -h * [0.72, 1.04, 0.48][i], radius: 5 + 2 * sin(time * 5 + Double(i)))
            }
        default: break
        }
        return drawnFrame
    }

    private static func fish() {
        fill(shape(Point(x: 7, y: -1)) { p in
            p.line(to: Point(x: 16, y: -7))
            p.line(to: Point(x: 17, y: 3))
            p.line(to: Point(x: 8, y: 1))
        }, jade)
        fill(shape(Point(x: -11, y: 0)) { p in
            curve(p, -6, -9, 3, -6, 10, -1)
            curve(p, 5, 8, -6, 8, -11, 0)
        }, color(0xABD6C2), to: jade)
        oval(-6, -2, 2, 2, ink)
    }

    private static func ball(angle: Double) {
        NSGraphicsContext.current?.cgContext.rotate(by: angle)
        oval(-10, -10, 20, 20, orange)
        let stripe = shape(Point(x: -8.9, y: -4.4)) { p in
            curve(p, -3, -1, 2, 1, 9.9, -1)
            curve(p, 10, -3, 9.1, -5.4, 7.8, -6.2)
            curve(p, 2.5, -4.8, -4.1, -6.2, -6.6, -7.5)
            curve(p, -7.8, -6.5, -8.4, -5.5, -8.9, -4.4)
        }
        fill(stripe, pearl)
    }

    private static func heart() {
        fill(shape(Point(x: 0, y: 8)) { p in
            curve(p, -3, 4, -12, 0, -8, -6)
            curve(p, -5, -10, -1, -8, 0, -5)
            curve(p, 3, -10, 9, -9, 10, -4)
            curve(p, 12, 0, 6, 4, 0, 8)
        }, color(0xF78E82))
    }

    private static func star(x: CGFloat, y: CGFloat, radius r: CGFloat) {
        fill(shape(Point(x: x, y: y - r)) { p in
            curve(p, x + 0.8, y - 1.2, x + 1.5, y - 1, x + r, y)
            curve(p, x + 1.4, y + 1.1, x + 0.9, y + 1.3, x, y + r)
            curve(p, x - 0.8, y + 1.3, x - 1.3, y + 0.8, x - r, y)
            curve(p, x - 0.5, y - 1.4, x - 0.5, y - 1.4, x, y - r)
        }, orange)
    }
}
