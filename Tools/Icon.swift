import AppKit
let image = NSImage(size:NSSize(width:1024,height:1024))
image.lockFocus()
let bg = NSBezierPath(roundedRect:NSRect(x:88,y:88,width:848,height:848),xRadius:195,yRadius:195)
bg.addClip()
NSGradient(starting:NSColor(red:1,green:0.94,blue:0.76,alpha:1),ending:NSColor(red:0.79,green:0.94,blue:0.87,alpha:1))!.draw(in:bg,angle:90)
NSColor(red:1,green:0.69,blue:0.24,alpha:1).setFill()
NSBezierPath(ovalIn:NSRect(x:427,y:463,width:337,height:337)).fill()
for (i,c) in [0x81bbae,0x338c77,0x125e51].enumerated(){
    NSColor(red:CGFloat(c>>16)/255,green:CGFloat((c>>8)&255)/255,blue:CGFloat(c&255)/255,alpha:1).setFill()
    let p=NSBezierPath()
    p.move(to:NSPoint(x:0,y:0))
    p.line(to:NSPoint(x:0,y:690-i*100))
    p.curve(to:NSPoint(x:1024,y:610-i*55),controlPoint1:NSPoint(x:340,y:710-i*180),controlPoint2:NSPoint(x:410,y:200-i*113))
    p.line(to:NSPoint(x:1024,y:0));p.close();p.fill()
}
let mark=NSBezierPath()
mark.move(to:NSPoint(x:300,y:435));mark.line(to:NSPoint(x:452,y:290));mark.line(to:NSPoint(x:740,y:598))
mark.lineWidth=82;mark.lineCapStyle = .round;mark.lineJoinStyle = .round;NSColor.white.setStroke();mark.stroke()
image.unlockFocus()
let bitmap=NSBitmapImageRep(data:image.tiffRepresentation!)!
try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/art.png"))
