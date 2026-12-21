import SwiftUI

extension Color {
    init(rgb value:Int) {
        self.init(.sRGB,red:Double(value>>16)/255,green:Double((value>>8)&255)/255,blue:Double(value&255)/255)
    }
    static let ink = Color(rgb:0x163F39)
    static let moss = Color(rgb:0x146956)
    static let mint = Color(rgb:0xE4F2E9)
    static let paper = Color(rgb:0xFCFCF7)
    static let soft = Color(rgb:0x647D76)
}

// All artwork is drawn in a 350 × 128 coordinate system.
struct Landscape: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x:size.width/350,y:size.height/128)
            let rect = CGRect(x:0,y:0,width:350,height:128)
            ctx.fill(Path(rect),with:.linearGradient(Gradient(colors:[Color(rgb:0xE7F4EE),Color(rgb:0xFFF3D5)]),startPoint:.zero,endPoint:CGPoint(x:70,y:104)))
            func disc(_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
                let rx = r * (size.height/128) / (size.width/350)
                ctx.fill(Path(ellipseIn:CGRect(x:x-rx,y:y-r,width:rx*2,height:r*2)),with:.color(color))
            }
            disc(255,70,35,.white.opacity(0.24))
            disc(255,70,27,Color(rgb:0xFFDE95).opacity(0.38))
            disc(255,70,21,Color(rgb:0xFFB653))
            func ridge(_ color:Int,_ points:[Double]) {
                var p = Path()
                p.move(to:CGPoint(x:0,y:points[0]))
                for i in stride(from:1,to:points.count,by:6) {
                    p.addCurve(to:CGPoint(x:points[i+4],y:points[i+5]),control1:CGPoint(x:points[i],y:points[i+1]),control2:CGPoint(x:points[i+2],y:points[i+3]))
                }
                p.addLine(to:CGPoint(x:350,y:130));p.addLine(to:CGPoint(x:0,y:130));p.closeSubpath()
                ctx.fill(p,with:.color(Color(rgb:color)))
            }
            ridge(0xB8D6C6,[84,45,90,69,68,105,73,142,82,155,54,191,64,231,79,250,87,286,74,315,67,320,49,350,48])
            ridge(0x85BAAA,[80,30,68,64,75,96,88,141,105,166,74,198,81,221,86,243,95,280,82,312,71,333,60,350,66])
            ridge(0x589A89,[96,44,75,84,83,124,98,169,115,180,86,218,93,262,102,304,78,350,76])
            ridge(0xC4DED0,[101,95,99,160,99,224,100,270,100,310,98,350,97])
            for i in 0..<17 {
                let x = 253+sin(Double(i)*12)*13
                let w = 3+abs(cos(Double(i)*2))*14
                ctx.fill(Path(roundedRect:CGRect(x:x-w/2,y:101+Double(i)*1.55,width:w,height:1.2),cornerRadius:0.6),with:.color(Color(rgb:0xFFF2C3)))
            }
            ridge(0x368276,[82,43,84,50,95,95,96,130,97,144,105,184,107,242,111,248,127,350,130])
            ridge(0x175E54,[89,34,86,73,108,100,108,163,108,180,126,225,128,273,119,321,87,350,84])
            func pine(_ x:Double,_ y:Double,_ h:Double) {
                var tree = Path()
                for i in 0...4 {
                    let t = Double(i), w = h*(0.065+t*0.025), top = y-h+h*0.15*t
                    tree.move(to:CGPoint(x:x,y:top))
                    tree.addLine(to:CGPoint(x:x+w,y:top+h*0.34))
                    tree.addLine(to:CGPoint(x:x-w,y:top+h*0.34));tree.closeSubpath()
                }
                tree.addRect(CGRect(x:x-0.7,y:y-h*0.2,width:1.4,height:h*0.24))
                ctx.fill(tree,with:.color(Color(rgb:0x175E54)))
            }
            for i in 0..<16 {
                pine(Double(i)*5,94+Double(i)*1.1,10+abs(sin(Double(i)*4))*16)
                pine(279+Double(i)*5,114-Double(i)*1.6,8+abs(sin(Double(i)*11))*23)
            }
            pine(327,99,49);pine(17,98,36)
            for (x,y,w) in [(217.0,53.0,6.0),(234,44,4),(204,59,3)] {
                var p = Path()
                p.move(to:CGPoint(x:x-w,y:y-2))
                p.addQuadCurve(to:CGPoint(x:x,y:y+1),control:CGPoint(x:x-1,y:y-2))
                p.addQuadCurve(to:CGPoint(x:x+w,y:y-3),control:CGPoint(x:x+1,y:y-3))
                ctx.stroke(p,with:.color(.ink),style:StrokeStyle(lineWidth:1.2,lineCap:.round))
            }
        }.accessibilityHidden(true)
    }
}
