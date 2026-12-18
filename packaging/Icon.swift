import AppKit
let output = URL(fileURLWithPath: CommandLine.arguments[1])
for base in [16,32,128,256,512] {
    for scale in [1,2] {
        let side = base * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:side,pixelsHigh:side,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:bitmap)
        let factor = CGFloat(side)/1024
        NSGraphicsContext.current!.cgContext.scaleBy(x:factor,y:factor)
        let tile = NSBezierPath(roundedRect:NSRect(x:86,y:86,width:852,height:852),xRadius:192,yRadius:192)
        let gradient = NSGradient(starting:NSColor(srgbRed:0.25,green:0.19,blue:0.78,alpha:1),ending:NSColor(srgbRed:0.53,green:0.54,blue:1,alpha:1))!
        gradient.draw(in:tile,angle:80)
        NSColor.white.setFill()
        NSColor.white.setStroke()
        let rays = NSBezierPath()
        rays.lineCapStyle = .round
        rays.lineWidth = 40
        for angle in [0,45,90,135,180,225] {
            let r = Double(angle) * .pi/180
            rays.move(to:NSPoint(x:452+162*cos(r),y:574+162*sin(r)))
            rays.line(to:NSPoint(x:452+268*cos(r),y:574+268*sin(r)))
        }
        rays.stroke()
        let arrow = NSBezierPath()
        arrow.move(to:NSPoint(x:423,y:605))
        for (x,y) in [(830,437),(661,390),(765,244),(683,190),(580,345),(478,219)] {
            arrow.line(to:NSPoint(x:x,y:y))
        }
        arrow.close()
        arrow.fill()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
        try bitmap.representation(using:.png,properties:[:])!.write(to:output.appendingPathComponent(name))
    }
}
