// Draws the app's icon: the front of a Drobo, with its bays, their lights and the blue row that shows how full it is.
// Run make-icon.sh after changing this; the app is built from the finished AppIcon.icns.
import AppKit

let space = CGColorSpace(name: CGColorSpace.sRGB)!
func rgb(_ hex: Int, _ a: CGFloat = 1) -> CGColor {
    CGColor(colorSpace: space, components: [CGFloat(hex >> 16 & 255) / 255, CGFloat(hex >> 8 & 255) / 255, CGFloat(hex & 255) / 255, a])!
}

func rounded(_ r: CGRect, _ radius: CGFloat) -> CGPath { NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).cgPath }

func fade(_ c: CGContext, _ path: CGPath, _ colors: [CGColor], from: CGPoint, to: CGPoint) {
    c.saveGState()
    c.addPath(path)
    c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    c.restoreGState()
}

func light(_ c: CGContext, _ r: CGRect, _ top: Int, _ bottom: Int, glow: CGFloat) {
    let p = rounded(r, min(r.width, r.height) / 2)
    c.saveGState()
    c.setShadow(offset: .zero, blur: glow, color: rgb(bottom, 0.95))
    c.setFillColor(rgb(bottom))
    c.addPath(p)
    c.fillPath()
    c.restoreGState()
    fade(c, p, [rgb(top), rgb(bottom)], from: CGPoint(x: r.midX, y: r.maxY), to: CGPoint(x: r.midX, y: r.minY))
}

/// Everything is placed on a 1024 point canvas.
func icon(_ pixels: Int) -> Data {
    let c = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = CGFloat(pixels) / 1024
    c.scaleBy(x: k, y: k)

    // The box. Shadow offsets and blurs aren't scaled with the canvas, so they're scaled here.
    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = rounded(body, 186)
    c.saveGState()
    c.setShadow(offset: CGSize(width: 0, height: -12 * k), blur: 26 * k, color: rgb(0, 0.45))
    c.setFillColor(rgb(0x17181C))
    c.addPath(shape)
    c.fillPath()
    c.restoreGState()
    fade(c, shape, [rgb(0x4A4E59), rgb(0x24262C), rgb(0x121317)], from: CGPoint(x: 512, y: 924), to: CGPoint(x: 512, y: 100))

    // Light on its edge, strongest at the top.
    c.saveGState()
    c.addPath(shape)
    c.clip()
    c.addPath(shape.copy(strokingWithWidth: 14, lineCap: .round, lineJoin: .round, miterLimit: 1))
    c.clip()
    c.drawLinearGradient(CGGradient(colorsSpace: space, colors: [rgb(0xFFFFFF, 0.5), rgb(0xFFFFFF, 0.06)] as CFArray, locations: nil)!, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 300), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    c.restoreGState()

    let bays = 5
    let gap: CGFloat = 22
    let left: CGFloat = 186, right: CGFloat = 838, top: CGFloat = 838
    let bottom: CGFloat = 290
    let high = (top - bottom - gap * CGFloat(bays - 1)) / CGFloat(bays)
    for i in 0..<bays {
        let y = top - high - CGFloat(i) * (high + gap)
        let bay = CGRect(x: left, y: y, width: right - left, height: high)
        let slot = rounded(bay, 24)
        fade(c, slot, [rgb(0x08090B), rgb(0x1B1D22)], from: CGPoint(x: 512, y: bay.maxY), to: CGPoint(x: 512, y: bay.minY))
        // The lower lip catches the light.
        c.saveGState()
        c.addPath(slot)
        c.clip()
        c.setStrokeColor(rgb(0xFFFFFF, 0.16))
        c.setLineWidth(5)
        c.addPath(rounded(bay.offsetBy(dx: 0, dy: 3).insetBy(dx: -3, dy: 0), 24))
        c.strokePath()
        c.restoreGState()
        let lamp = CGRect(x: bay.maxX - 62, y: bay.midY - 30, width: 26, height: 60)
        light(c, lamp, 0xC4FFD0, 0x2FD158, glow: 34 * k)
    }

    let count = 10, lit = 6, size: CGFloat = 34
    let step = (right - left - 60 - size) / CGFloat(count - 1)
    for i in 0..<count {
        let dot = CGRect(x: left + 30 + CGFloat(i) * step, y: 200, width: size, height: size)
        if i < lit {
            light(c, dot, 0xBFE4FF, 0x2E8BFF, glow: 34 * k)
        } else {
            c.setFillColor(rgb(0x08090B))
            c.fillEllipse(in: dot)
        }
    }
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
// No 16 or 32 point pictures: macOS 27 puts those on a grey tile, but shrinks the bigger ones as they are.
for points in [128, 256, 512] {
    try icon(points).write(to: folder.appendingPathComponent("icon_\(points)x\(points).png"))
    try icon(points * 2).write(to: folder.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
