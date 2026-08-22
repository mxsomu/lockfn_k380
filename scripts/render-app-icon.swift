import AppKit
import Foundation

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let bgURL = root.appendingPathComponent("Resources/AppIcon-bg.jpg")
let pngURL = root.appendingPathComponent("Resources/AppIcon-1024.png")

guard let bg = NSImage(contentsOf: bgURL) else {
    fputs("missing background \(bgURL.path)\n", stderr)
    exit(1)
}

let canvas = NSSize(width: 1024, height: 1024)
let image = NSImage(size: canvas)
image.lockFocus()
bg.draw(
    in: NSRect(origin: .zero, size: canvas),
    from: NSRect(origin: .zero, size: bg.size),
    operation: .copy,
    fraction: 1
)

let fontName = ["Didot", "Bodoni 72", "New York", "Georgia"]
    .compactMap { NSFont(name: $0, size: 400) }
    .first ?? NSFont.systemFont(ofSize: 400, weight: .medium)

let paragraph = NSMutableParagraphStyle()
paragraph.alignment = .center
let shadow = NSShadow()
shadow.shadowColor = NSColor(white: 0, alpha: 0.18)
shadow.shadowBlurRadius = 8
shadow.shadowOffset = NSSize(width: 0, height: -4)
let attrs: [NSAttributedString.Key: Any] = [
    .font: fontName,
    .foregroundColor: NSColor(calibratedWhite: 0.14, alpha: 1),
    .paragraphStyle: paragraph,
    .shadow: shadow,
    .kern: -6
]
let text = NSAttributedString(string: "Fn", attributes: attrs)
let textSize = text.size()
let drawRect = NSRect(
    x: (canvas.width - textSize.width) / 2,
    y: (canvas.height - textSize.height) / 2 - 24,
    width: textSize.width,
    height: textSize.height
)
text.draw(in: drawRect)
image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fputs("png encode failed\n", stderr)
    exit(1)
}
try png.write(to: pngURL)
print("wrote \(pngURL.path)")
