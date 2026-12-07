import AppKit
import Foundation

let outputPath = CommandLine.arguments.dropFirst().first ?? "build/AppIcon-1024.png"
let size = 1024.0
let canvas = NSImage(size: NSSize(width: size, height: size))
canvas.lockFocus()

let bounds = NSRect(x: 0, y: 0, width: size, height: size)
let background = NSGradient(colors: [
    NSColor(calibratedRed: 0.10, green: 0.31, blue: 0.28, alpha: 1),
    NSColor(calibratedRed: 0.20, green: 0.53, blue: 0.39, alpha: 1),
    NSColor(calibratedRed: 0.35, green: 0.67, blue: 0.47, alpha: 1)
])!
background.draw(in: bounds, angle: 315)

// Soft inset frame gives the icon depth while keeping a clear silhouette at Dock size.
let frame = NSBezierPath(roundedRect: NSRect(x: 38, y: 38, width: 948, height: 948), xRadius: 210, yRadius: 210)
NSColor.white.withAlphaComponent(0.13).setStroke()
frame.lineWidth = 3
frame.stroke()

let shellRect = NSRect(x: 190, y: 115, width: 644, height: 794)
let shell = NSBezierPath(roundedRect: shellRect, xRadius: 120, yRadius: 120)
NSColor(calibratedRed: 0.93, green: 0.89, blue: 0.77, alpha: 1).setFill()
shell.fill()

let shellHighlight = NSBezierPath(roundedRect: NSRect(x: 211, y: 136, width: 602, height: 752), xRadius: 104, yRadius: 104)
NSColor(calibratedRed: 0.98, green: 0.96, blue: 0.88, alpha: 1).setFill()
shellHighlight.fill()

// Screen bezel and a compact pixel landscape.
let bezel = NSBezierPath(roundedRect: NSRect(x: 285, y: 505, width: 454, height: 315), xRadius: 49, yRadius: 49)
NSColor(calibratedRed: 0.13, green: 0.19, blue: 0.18, alpha: 1).setFill()
bezel.fill()
let screen = NSRect(x: 317, y: 537, width: 390, height: 251)
NSColor(calibratedRed: 0.68, green: 0.81, blue: 0.57, alpha: 1).setFill()
NSBezierPath(roundedRect: screen, xRadius: 14, yRadius: 14).fill()

func pixel(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ color: NSColor) {
    color.setFill()
    NSBezierPath(rect: NSRect(x: x, y: y, width: width, height: height)).fill()
}

let deepGreen = NSColor(calibratedRed: 0.17, green: 0.34, blue: 0.28, alpha: 1)
let midGreen = NSColor(calibratedRed: 0.34, green: 0.52, blue: 0.34, alpha: 1)
let lightGreen = NSColor(calibratedRed: 0.84, green: 0.87, blue: 0.65, alpha: 1)
pixel(317, 537, 390, 251, NSColor(calibratedRed: 0.68, green: 0.81, blue: 0.57, alpha: 1))
pixel(349, 690, 64, 48, lightGreen)
pixel(397, 667, 47, 71, lightGreen)
pixel(578, 676, 32, 45, lightGreen)
pixel(622, 648, 53, 68, lightGreen)
pixel(317, 537, 390, 57, midGreen)
pixel(317, 537, 390, 30, deepGreen)
pixel(347, 624, 44, 22, midGreen)
pixel(391, 646, 41, 22, midGreen)
pixel(432, 668, 57, 22, midGreen)
pixel(489, 646, 45, 22, midGreen)
pixel(534, 624, 50, 22, midGreen)
pixel(584, 646, 42, 22, midGreen)

// Direction pad.
let dpadBase = NSBezierPath(roundedRect: NSRect(x: 287, y: 277, width: 188, height: 188), xRadius: 94, yRadius: 94)
NSColor(calibratedRed: 0.83, green: 0.78, blue: 0.65, alpha: 1).setFill()
dpadBase.fill()
let dpad = NSBezierPath(roundedRect: NSRect(x: 353, y: 294, width: 55, height: 154), xRadius: 15, yRadius: 15)
dpad.appendRoundedRect(NSRect(x: 304, y: 343, width: 154, height: 55), xRadius: 15, yRadius: 15)
NSColor(calibratedRed: 0.20, green: 0.25, blue: 0.23, alpha: 1).setFill()
dpad.fill()

// Two bright action buttons.
func button(_ rect: NSRect, color: NSColor) {
    let shadow = NSBezierPath(ovalIn: NSRect(x: rect.minX, y: rect.minY - 8, width: rect.width, height: rect.height))
    NSColor(calibratedRed: 0.70, green: 0.37, blue: 0.31, alpha: 1).setFill()
    shadow.fill()
    let face = NSBezierPath(ovalIn: rect)
    color.setFill()
    face.fill()
    NSColor.white.withAlphaComponent(0.28).setStroke()
    face.lineWidth = 4
    face.stroke()
}
button(NSRect(x: 601, y: 347, width: 91, height: 91), color: NSColor(calibratedRed: 0.80, green: 0.36, blue: 0.31, alpha: 1))
button(NSRect(x: 700, y: 273, width: 91, height: 91), color: NSColor(calibratedRed: 0.80, green: 0.36, blue: 0.31, alpha: 1))

// Small menu and status details.
let menu = NSBezierPath(roundedRect: NSRect(x: 448, y: 202, width: 128, height: 25), xRadius: 12, yRadius: 12)
NSColor(calibratedRed: 0.72, green: 0.67, blue: 0.55, alpha: 1).setFill()
menu.fill()
NSColor(calibratedRed: 0.30, green: 0.36, blue: 0.32, alpha: 1).setFill()
NSBezierPath(ovalIn: NSRect(x: 484, y: 211, width: 9, height: 9)).fill()
NSBezierPath(ovalIn: NSRect(x: 531, y: 211, width: 9, height: 9)).fill()

canvas.unlockFocus()
guard let tiff = canvas.tiffRepresentation,
      let bitmap = NSBitmapImageRep(data: tiff),
      let png = bitmap.representation(using: .png, properties: [:]) else {
    fatalError("Could not render app icon")
}
try png.write(to: URL(fileURLWithPath: outputPath), options: .atomic)
print("Rendered \(outputPath)")
