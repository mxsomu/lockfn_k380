import AppKit

enum StatusBarIcon {
    static func image(kind: StatusPresentation.Kind, usesText: Bool) -> NSImage {
        let suffix = usesText ? L(StatusPresentation.barTextKey(kind)) : nil
        let glyph = usesText ? nil : StatusPresentation.glyphName(kind)
        let fn = "Fn"
        let font = NSFont.menuBarFont(ofSize: 13)
        let fnWidth = (fn as NSString).size(withAttributes: [.font: font]).width
        let extra: CGFloat
        if let suffix {
            extra = 6 + (suffix as NSString).size(withAttributes: [.font: font]).width
        } else {
            extra = 14
        }
        let size = NSSize(width: ceil(fnWidth + extra + 4), height: 18)
        return NSImage(size: size, flipped: false) { rect in
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor.black
            ]
            (fn as NSString).draw(at: NSPoint(x: 1, y: 2), withAttributes: attrs)
            if let suffix {
                (suffix as NSString).draw(
                    at: NSPoint(x: fnWidth + 6, y: 2),
                    withAttributes: attrs
                )
            } else if let glyph {
                drawGlyph(glyph, in: NSRect(x: fnWidth + 5, y: 3, width: 12, height: 12))
            }
            return true
        }.withTemplate()
    }

    private static func drawGlyph(_ name: String, in rect: NSRect) {
        NSColor.black.set()
        switch name {
        case "filled":
            NSBezierPath(ovalIn: rect.insetBy(dx: 2, dy: 2)).fill()
        case "hollow":
            let path = NSBezierPath(ovalIn: rect.insetBy(dx: 2, dy: 2))
            path.lineWidth = 1.4
            path.stroke()
        case "x":
            let p = NSBezierPath()
            p.lineWidth = 1.6
            p.lineCapStyle = .round
            p.move(to: NSPoint(x: rect.minX + 3, y: rect.minY + 3))
            p.line(to: NSPoint(x: rect.maxX - 3, y: rect.maxY - 3))
            p.move(to: NSPoint(x: rect.maxX - 3, y: rect.minY + 3))
            p.line(to: NSPoint(x: rect.minX + 3, y: rect.maxY - 3))
            p.stroke()
        case "lock":
            let body = NSBezierPath(roundedRect: NSRect(x: rect.minX + 3, y: rect.minY + 1.5, width: 6, height: 5), xRadius: 0.8, yRadius: 0.8)
            body.fill()
            let shackle = NSBezierPath()
            shackle.lineWidth = 1.3
            shackle.appendArc(
                withCenter: NSPoint(x: rect.midX, y: rect.minY + 7.2),
                radius: 2.2,
                startAngle: 0,
                endAngle: 180,
                clockwise: false
            )
            shackle.stroke()
        case "warn":
            let p = NSBezierPath()
            p.move(to: NSPoint(x: rect.midX, y: rect.maxY - 1.5))
            p.line(to: NSPoint(x: rect.maxX - 1.5, y: rect.minY + 1.5))
            p.line(to: NSPoint(x: rect.minX + 1.5, y: rect.minY + 1.5))
            p.close()
            p.lineWidth = 1.2
            p.stroke()
        default:
            for i in 0..<3 {
                let x = rect.minX + 2 + CGFloat(i) * 3.2
                NSBezierPath(ovalIn: NSRect(x: x, y: rect.midY - 1.1, width: 2.2, height: 2.2)).fill()
            }
        }
    }
}

private extension NSImage {
    func withTemplate() -> NSImage {
        isTemplate = true
        return self
    }
}
