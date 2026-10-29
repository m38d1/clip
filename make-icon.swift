import AppKit

let canvas: CGFloat = 1024

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let image = NSImage(size: NSSize(width: canvas, height: canvas))
image.lockFocus()

let tileRect = NSRect(x: 84, y: 84, width: 856, height: 856)
let tile = NSBezierPath(roundedRect: tileRect, xRadius: 198, yRadius: 198)
NSGradient(colors: [color(0x0AC2A0), color(0x2F6BFF)])!.draw(in: tile, angle: -52)

tile.lineWidth = 6
color(0xFFFFFF, 0.12).setStroke()
tile.stroke()

let shadow = NSShadow()
shadow.shadowColor = NSColor.black.withAlphaComponent(0.18)
shadow.shadowBlurRadius = 22
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()

// Clipboard body: white rounded board.
let boardRect = NSRect(x: 292, y: 210, width: 440, height: 560)
let board = NSBezierPath(roundedRect: boardRect, xRadius: 56, yRadius: 56)
NSColor.white.withAlphaComponent(0.97).setFill()
board.fill()

NSShadow().set()

// Clip at the top: dark pill overlapping the board edge.
let clipRect = NSRect(x: 432, y: 728, width: 160, height: 96)
let clip = NSBezierPath(roundedRect: clipRect, xRadius: 34, yRadius: 34)
color(0x123A5E).setFill()
clip.fill()

let clipHole = NSBezierPath(roundedRect: NSRect(x: 472, y: 756, width: 80, height: 40), xRadius: 20, yRadius: 20)
NSColor.white.setFill()
clipHole.fill()

// Text lines on the board.
func line(_ y: CGFloat, _ width: CGFloat, alpha: CGFloat) {
    let path = NSBezierPath(roundedRect: NSRect(x: 356, y: y, width: width, height: 44), xRadius: 22, yRadius: 22)
    color(0x0AC2A0, alpha).setFill()
    path.fill()
}

line(560, 316, alpha: 0.85)
line(468, 316, alpha: 0.55)
line(376, 220, alpha: 0.35)

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("could not render icon")
}

let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "icon.png")
try png.write(to: output)
print("wrote \(output.path)")
