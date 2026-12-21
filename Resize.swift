import AppKit
import SwiftUI

enum CardSize {
    static let original = CGSize(width:350,height:512)
    static func fit(_ size: CGSize, on screen: CGRect) -> CGSize {
        CGSize(width:min(screen.width,max(220,size.width.rounded())),
               height:min(screen.height,max(300,size.height.rounded())))
    }
    static func contained(_ rect:CGRect, in screen:CGRect) -> CGRect {
        CGRect(x:max(screen.minX,min(screen.maxX - rect.width,rect.minX.rounded())),
               y:max(screen.minY,min(screen.maxY - rect.height,rect.minY.rounded())),width:rect.width,height:rect.height)
    }
}

struct ScaledCard: View {
    let card: Card
    var body: some View {
        GeometryReader { geo in
            // Scale text uniformly, while giving each layout axis its own available space.
            let w = max(1,geo.size.width), h = max(1,geo.size.height)
            let scale = min(w/248,h/338,pow(w*h/150000,0.19))
            card.frame(width:w/scale,height:h/scale).overlay(alignment:.bottomTrailing) {
                Path { p in
                    for i in [13.0,17.0] {
                        p.move(to: CGPoint(x:24-i,y:18))
                        p.addLine(to:CGPoint(x:18,y:24-i))
                    }
                }.stroke(Color.soft.opacity(0.52), style:StrokeStyle(lineWidth:1.6,lineCap:.round))
                    .frame(width:24,height:24).padding(5).allowsHitTesting(false)
            }
            .scaleEffect(scale,anchor:.topLeading)
        }
    }
}

// Keep only the perimeter above the hosting view. The interior remains fully interactive.
@MainActor final class Grip: NSView {
    private var dx = 0, dy = 0
    private var start: (point:CGPoint, rect:CGRect, screen:CGRect)?
    static func install(on parent:NSView) {
        for x in -1...1 {
            for y in -1...1 where x != 0 || y != 0 {
                let corner:CGFloat = 19
                let thickness:CGFloat = x*y == 0 ? 7 : corner
                let size = parent.bounds.size
                let view = Grip(frame:CGRect(
                    x:x < 0 ? 0 : x > 0 ? size.width-thickness : corner,
                    y:y < 0 ? 0 : y > 0 ? size.height-thickness : corner,
                    width:x == 0 ? size.width-2*corner : thickness,
                    height:y == 0 ? size.height-2*corner : thickness))
                view.dx = x; view.dy = y
                view.autoresizingMask = [x < 0 ? .maxXMargin : x > 0 ? .minXMargin : .width,
                                         y < 0 ? .maxYMargin : y > 0 ? .minYMargin : .height]
                view.toolTip = "拖动调整卡片大小"
                parent.addSubview(view)
            }
        }
    }
    override var mouseDownCanMoveWindow:Bool { false }
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
    override func resetCursorRects() {
        if #available(macOS 15.0,*) {
            let edge:NSCursor.FrameResizePosition
            switch (dx,dy) {
            case (-1,1):edge = .topLeft
            case (1,1):edge = .topRight
            case (-1,-1):edge = .bottomLeft
            case (1,-1):edge = .bottomRight
            case (0,1):edge = .top
            case (0,-1):edge = .bottom
            case (-1,0):edge = .left
            default:edge = .right
            }
            addCursorRect(bounds,cursor:.frameResize(position:edge,directions:.all))
        } else { addCursorRect(bounds,cursor:dx == 0 ? .resizeUpDown : .resizeLeftRight) }
    }
    override func mouseDown(with event:NSEvent) {
        guard let window, let frame = window.screen?.visibleFrame else { return }
        start = (window.convertPoint(toScreen:event.locationInWindow),window.frame,frame)
    }
    override func mouseDragged(with event:NSEvent) {
        guard let window, let start else {return}
        let point = window.convertPoint(toScreen:event.locationInWindow)
        let r = start.rect
        let a = CGFloat(dx) * (point.x-start.point.x)
        let b = CGFloat(dy) * (point.y-start.point.y)
        let area = start.screen
        let limitX = dx < 0 ? r.maxX-area.minX : area.maxX-r.minX
        let limitY = dy < 0 ? r.maxY-area.minY : area.maxY-r.minY
        let requested = CGSize(width:dx == 0 ? r.width : min(r.width+a,limitX),
                               height:dy == 0 ? r.height : min(r.height+b,limitY))
        let size = CardSize.fit(requested,on:area)
        let x = dx < 0 ? r.maxX-size.width : r.minX
        let y = dy < 0 ? r.maxY-size.height : r.minY
        let rect = CardSize.contained(CGRect(origin:CGPoint(x:x,y:y),size:size),in:start.screen)
        if rect != window.frame { window.setFrame(rect,display:true) }
    }
    override func mouseUp(with event:NSEvent) { start = nil }
}
