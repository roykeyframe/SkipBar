import AppKit

// Same mark for the Finder tile and the monochrome status-item template.
enum SkipIcon {
    static func mark(in c: CGContext, paused: Bool = false) {
        // 16 x 16 points. Small radius on all corners to keep optical weight.
        if paused {
            for x: CGFloat in [4.0, 9.0] {
                c.addPath(CGPath(roundedRect: CGRect(x:x,y:2.5,width:3,height:11),cornerWidth:0.8,cornerHeight:0.8,transform:nil))
            }
        } else {
            c.move(to:CGPoint(x:1.5,y:3.15))
            c.addCurve(to:CGPoint(x:2.84,y:2.45),control1:CGPoint(x:1.5,y:2.35),control2:CGPoint(x:2.15,y:2.02))
            c.addLine(to:CGPoint(x:10.36,y:7.29))
            c.addCurve(to:CGPoint(x:10.36,y:8.71),control1:CGPoint(x:10.96,y:7.67),control2:CGPoint(x:10.96,y:8.33))
            c.addLine(to:CGPoint(x:2.84,y:13.55))
            c.addCurve(to:CGPoint(x:1.5,y:12.85),control1:CGPoint(x:2.15,y:13.98),control2:CGPoint(x:1.5,y:13.65))
            c.closePath()
            c.addPath(CGPath(roundedRect:CGRect(x:12.0,y:2.25,width:2.5,height:11.5),cornerWidth:0.65,cornerHeight:0.65,transform:nil))
        }
        c.fillPath()
    }
    static func menu(paused: Bool) -> NSImage {
        let image = NSImage(size:NSSize(width:16,height:16),flipped:false) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else {return false}
            c.setFillColor(CGColor(gray:0,alpha:1))
            mark(in:c,paused:paused)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "SkipBar"
        return image
    }
}

#if MAKE_ICONS
@main struct Export {
    static func icon(size: Int, to path:String, menu:Bool = false, paused:Bool = false) throws {
        let c = CGContext(data:nil,width:size,height:size,bitsPerComponent:8,bytesPerRow:0,
                          space:CGColorSpace(name:CGColorSpace.sRGB)!,bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)!
        let white = CGColor(gray:1,alpha:1)
        let black = CGColor(gray:0,alpha:1)
        c.scaleBy(x:CGFloat(size)/1024,y:CGFloat(size)/1024)
        c.setFillColor(black)
        if menu {
            c.fill(CGRect(x:0,y:0,width:1024,height:1024))
            c.scaleBy(x:64,y:64)
        } else {
            let tile = CGMutablePath()
            tile.move(to:.init(x:512,y:100))
            for i in 0..<4 {
                let t = CGAffineTransform(translationX:512,y:512).rotated(by:CGFloat(i)*(.pi/2)).translatedBy(x:-512,y:-512)
                tile.addLine(to:.init(x:619,y:100),transform:t)
                tile.addCurve(to:.init(x:861,y:163),control1:.init(x:763,y:100),control2:.init(x:813,y:115),transform:t)
                tile.addCurve(to:.init(x:924,y:405),control1:.init(x:909,y:211),control2:.init(x:924,y:261),transform:t)
                tile.addLine(to:.init(x:924,y:512),transform:t)
            }
            tile.closeSubpath()
            c.addPath(tile); c.fillPath()
            let scale: CGFloat = size <= 32 ? 35.5 : 33.5
            c.translateBy(x:512 - 8*scale,y:512 - 8*scale)
            c.scaleBy(x:scale,y:scale)
        }
        c.setFillColor(white)
        SkipIcon.mark(in:c,paused:paused)
        let data = NSBitmapImageRep(cgImage:c.makeImage()!).representation(using:.png,properties:[:])!
        try data.write(to:URL(fileURLWithPath:path))
    }
    static func main() throws {
        for pt in [16,32,128,256,512] {
            for scale in [1,2] {
                try icon(size:pt*scale,to:"work/Icons.iconset/icon_\(pt)x\(pt)\(scale==1 ? "" : "@2x").png")
            }
        }
        try icon(size:32,to:"work/menu.png",menu:true)
        try icon(size:32,to:"work/paused.png",menu:true,paused:true)
    }
}
#endif

