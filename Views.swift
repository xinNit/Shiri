import SwiftUI
import AppKit

struct DragZone: NSViewRepresentable {
    final class Handle: NSView {
        override var mouseDownCanMoveWindow: Bool { false }
        override func mouseDown(with event:NSEvent) { window?.performDrag(with:event) }
        override func resetCursorRects() { addCursorRect(bounds,cursor:.openHand) }
    }
    func makeNSView(context:Context) -> Handle { Handle() }
    func updateNSView(_ nsView:Handle,context:Context) {}
}

struct Tap: ButtonStyle {
    var hover:Color = .ink.opacity(0.08)
    func makeBody(configuration:Configuration) -> some View {
        Surface(content:configuration.label,pressed:configuration.isPressed,hover:hover)
    }
    struct Surface:View {
        let content:Configuration.Label
        let pressed: Bool
        let hover:Color
        final class Hover: ObservableObject { @Published var over = false }
        @StateObject private var pointer = Hover()
        @Environment(\.isEnabled) var enabled
        var body:some View {
            content.contentShape(Rectangle())
                .background(RoundedRectangle(cornerRadius:12).fill(pointer.over && enabled ? hover : .clear))
                .scaleEffect(pressed ? 0.93 : 1)
                .onHover{pointer.over = $0}
        }
    }
}

struct Card: View {
    @ObservedObject var store: Store
    var menu: (Bool) -> Void
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let wide = w >= 365 && w >= h*1.06
            let header = min(150,wide ? h*0.225 : max(60,min(h*0.23,(h-208)*0.40)))
            layout(width:w,header:header,content:h-header,wide:wide)
        }
    }
    private func layout(width:CGFloat,header:CGFloat,content:CGFloat,wide:Bool) -> some View {
        let compact = width < 305
        let footer:CGFloat = min(62,max(46,content*0.15))
        let inset:CGFloat = compact ? 10 : 16
        return VStack(spacing:0) {
            ZStack(alignment:.top) {
                Landscape()
                DragZone().help("按住山景拖动到合适的位置")
                HStack(spacing:5) {
                    Button { menu(true) } label:{
                        HStack(spacing:compact ? 5 : 8) {
                            Image(systemName:store.habit.icon).font(.system(size:16,weight:.medium))
                                .foregroundStyle(Color.paper).frame(width:compact ? 28:34,height:compact ? 28:34)
                                .background(Color.moss,in:Circle())
                            Text(store.habit.name).font(.system(size:compact ? 17:19,weight:.bold)).lineLimit(1).frame(maxWidth:compact ? 85:125,alignment:.leading).fixedSize(horizontal:true,vertical:false)
                            Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
                        }.padding(3)
                    }.help("切换或新建习惯")
                    Spacer()
                    Button { store.insights.toggle() } label:{
                        Image(systemName:store.insights ? "calendar" : "chart.bar.fill").frame(width:compact ? 28:31,height:compact ? 28:31)
                            .background(.white.opacity(0.72),in:Circle())
                    }.help(store.insights ? "返回月历" : "查看统计")
                    Button { menu(false) } label:{
                        Image(systemName:"ellipsis").frame(width:compact ? 28:31,height:compact ? 28:31)
                            .background(.white.opacity(0.72),in:Circle())
                    }.help("管理习惯与设置")
                }.font(.system(size:14,weight:.semibold)).padding(.horizontal,inset).padding(.top,min(14,max(5,header*0.13-3)))
            }.frame(height:header)
            if store.insights {
                Trends(height:content-footer,store:store)
                action(height:footer*0.73,side:false).padding(.horizontal,inset+6)
                    .frame(height:footer,alignment:.top)
            } else if wide {
                HStack(spacing:0) {
                    CalendarPage(store:store,height:content-14)
                        .padding(.horizontal,12).padding(.bottom,10).padding(.top,4)
                    VStack(spacing:6) {
                        Summary(store:store,side:true)
                            .background(Color.mint.opacity(0.65),in:RoundedRectangle(cornerRadius:17))
                        action(height:42,side:true)
                    }.frame(width:max(112,width*0.285))
                        .padding(.trailing,16).padding(.vertical,16)
                }.frame(height:content)
            } else {
                let metrics = min(74,max(49,content*0.18))
                CalendarPage(store:store,height:content-footer-metrics)
                    .padding(.horizontal,inset)
                Summary(store:store,side:false).padding(.horizontal,inset)
                    .frame(height:metrics)
                action(height:footer*0.73,side:false).padding(.horizontal,inset+6)
                    .frame(height:footer,alignment:.top)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .foregroundStyle(Color.ink).buttonStyle(Tap())
            .background(Color.paper)
            .overlay(alignment:.bottom) {
                if let error = store.error {
                    Button { store.error = nil } label:{
                        Text(error+"  ×").font(.system(size:13)).padding().background(Color.red).foregroundStyle(.white)
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius:25,style:.continuous))
            .overlay(RoundedRectangle(cornerRadius:25,style:.continuous).strokeBorder(.white.opacity(0.52),lineWidth:1))
            .environment(\.colorScheme,.light)
    }
    private func action(height:CGFloat,side:Bool) -> some View {
            Button {
                if store.insights { store.insights = false }
                else if store.month != Day.month(store.today) { store.month = Day.month(store.today) }
                else { store.toggleToday() }
            } label: {
                let back = store.insights || store.month != Day.month(store.today)
                let done = !back && store.checked
                HStack(spacing:side ? 5:8) {
                    Image(systemName:back ? "arrow.uturn.backward" : done ? "checkmark.circle.fill" : "checkmark.circle")
                        .font(.system(size:17,weight:.semibold))
                    Text(store.insights ? "返回月历" : back ? "回到本月" : done ? "今日已打卡" : "今日打卡")
                        .font(.system(size:side ? 15:16,weight:.semibold))
                }.foregroundStyle(done ? Color.moss : Color.white)
                    .frame(maxWidth:.infinity).frame(height:height)
                    .background(done ? Color.mint : Color.moss,in:RoundedRectangle(cornerRadius:15))
            }
            .help(store.insights || store.month != Day.month(store.today) ? "返回" : store.checked ? "点击取消今天的打卡" : "记录今天")
    }

}

struct CalendarPage:View {
    @ObservedObject var store:Store
    let height:CGFloat
    func arrow(_ step:Int) -> some View {
        let blocked = step > 0 ? store.month >= Day.month(store.today) : Day.num(store.month,.year) <= 1
        return Button { store.month = Day.add(store.month,step,.month) } label:{
            Image(systemName:step > 0 ? "chevron.right":"chevron.left")
                .font(.system(size:13,weight:.semibold)).frame(width:32,height:30)
                .foregroundStyle(blocked ? Color.soft.opacity(0.3) : Color.ink)
        }.disabled(blocked).help(step > 0 ? "下个月" : "上个月")
    }
    var body:some View {
        let m = store.month, offset = Day.offset(m), days = Day.count(m)
        let h = store.habit
        let rows = (offset+days+6)/7
        let heading = min(48,max(32,height*0.16))
        let weekdays = min(26,max(18,height*0.09))
        let gridHeight = height-heading-weekdays
        let rowHeight = gridHeight/CGFloat(rows)
        VStack(spacing:0) {
            HStack(spacing:10) {
                arrow(-1)
                Text("\(String(Day.num(m,.year))) 年 \(Day.num(m,.month)) 月")
                    .font(.system(size:18,weight:.bold)).monospacedDigit()
                arrow(1)
            }.frame(height:heading)
            HStack(spacing:0) {
                ForEach(["一","二","三","四","五","六","日"],id:\.self) { day in
                    Text(day).font(.system(size:14,weight:.semibold)).foregroundStyle(Color.soft).frame(maxWidth:.infinity)
                }
            }.frame(height:weekdays)
            VStack(spacing:0) {
                ForEach(0..<rows,id:\.self) { row in
                    HStack(spacing:0) {
                        ForEach(0..<7,id:\.self) { col in
                            let n = row*7+col-offset
                            if n >= 0 && n < days {
                                let date = Day.add(m,n)
                                DayCell(date:date,now:store.today,rowHeight:rowHeight,marked:h.marks.contains(Day.key(date)))
                                    .frame(maxWidth:.infinity)
                            } else { Color.clear.frame(maxWidth:.infinity) }
                        }
                    }.frame(height:rowHeight)
                }
            }.frame(height:gridHeight)
        }.frame(height:height)
    }
}

struct Summary:View {
    @ObservedObject var store:Store
    let side:Bool
    var body:some View {
        let h = store.habit, m = store.month
        let total = h.stats(store.today), summary = h.monthCount(m,store.today)
        let layout = side ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:0))
        return layout {
            Metric(title:"当前连续",value:"\(total.current)",unit:"天")
            line
            Metric(title:m == Day.month(store.today) ? "本月打卡" : "当月打卡",value:"\(summary.done)",unit:"天")
            line
            Metric(title:"月完成率",value:summary.possible > 0 ? "\(summary.percent)" : "–",unit:"%")
        }.help("当月已打卡天数 ÷ 当月追踪天数（截至今天）。\n追踪从创建日和最早补打日中较早的一天开始。")
    }
    @ViewBuilder private var line:some View {
        if side { Rectangle().fill(Color.ink.opacity(0.1)).frame(height:1).padding(.horizontal,18) }
        else { divider }
    }
}
var divider: some View { Rectangle().fill(Color.ink.opacity(0.12)).frame(width:1,height:26) }
struct Metric:View {
    let title:String, value:String, unit:String
    var body:some View {
        VStack(spacing:2) {
            HStack(alignment:.firstTextBaseline,spacing:2) {
                Text(value).font(.system(size:20,weight:.bold,design:.rounded)).monospacedDigit()
                Text(unit).font(.system(size:12,weight:.medium))
            }
            Text(title).font(.system(size:13,weight:.medium)).foregroundStyle(Color.soft).lineLimit(1)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
}

struct DayCell:View {
    let date:Date, now:Date, rowHeight:CGFloat, marked:Bool
    var body:some View {
        let today = date == now, future = date > now
        let diameter = min(28,rowHeight-3)
        let status = future ? " 尚未到来" : marked ? " 已打卡" : " 未打卡"
        return Text(String(Day.num(date)))
                .font(.system(size:min(17,diameter*0.585),weight:today || marked ? .bold : .semibold,design:.rounded))
                .foregroundStyle(marked ? Color.white : future ? Color(rgb:0x94A59E) : Color.ink)
                .frame(width:diameter,height:diameter)
                .background(Circle().fill(marked ? Color.moss : today ? Color.mint : Color.clear))
                .overlay(Circle().strokeBorder(today ? Color(rgb:0xE5A340) : Color.clear,lineWidth:1.6))
                .frame(maxWidth:.infinity).frame(height:rowHeight)
                .accessibilityLabel(Day.key(date)+status)
                .allowsHitTesting(false)
    }
}

struct Trends:View {
    let height:CGFloat
    @ObservedObject var store:Store
    var body:some View {
        let h = store.habit, now = store.today, stats = h.stats(now)
        let metrics = min(68,height*0.216)
        let labels = min(31,height*0.095)
        let plots = height-metrics-2*labels-8
        let rowHeight = plots*0.54/7
        let chartHeight = plots*0.46
        let monday = Day.add(now,-Day.offset(now)-7*17)
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:0) {
                Metric(title:"累计打卡",value:"\(stats.total)",unit:"天")
                divider
                Metric(title:"最长连续",value:"\(stats.best)",unit:"天")
                divider
                Metric(title:"当前连续",value:"\(stats.current)",unit:"天")
            }.frame(height:metrics)
            HStack {
                Text("近 18 周").font(.system(size:14,weight:.bold))
                Spacer()
                Text("始于 "+h.first).font(.system(size:12)).foregroundStyle(Color.soft)
            }.frame(height:labels)
            HStack(spacing:0) {
                VStack(spacing:0) {
                    ForEach(["一","","三"," ","五","  ","日"],id:\.self) { label in
                        Text(label).font(.system(size:10)).foregroundStyle(Color.soft).frame(width:20,height:rowHeight)
                    }
                }
                ForEach(0..<18,id:\.self) { w in
                    VStack(spacing:0) {
                        ForEach(0..<7,id:\.self) { d in
                            let date = Day.add(monday,7*w+d), key = Day.key(date)
                            let marked = h.marks.contains(key)
                            RoundedRectangle(cornerRadius:3)
                                .fill(marked ? Color.moss : date > now ? .clear : Color(rgb:0xE1EAE4))
                                .frame(maxWidth:.infinity).frame(height:max(2,rowHeight-2)).padding(.horizontal,1).frame(height:rowHeight)
                                .help(key+(marked ? " 已打卡" : ""))
                        }
                    }
                }
            }.frame(height:rowHeight*7)
            Text("近半年打卡天数").font(.system(size:14,weight:.bold)).frame(height:labels)
            HStack(alignment:.bottom,spacing:0) {
                ForEach(0..<6,id:\.self) { i in
                    let month = Day.add(Day.month(now),i-5,.month)
                    let count = h.monthCount(month,now).done
                    VStack(spacing:2) {
                        Text("\(count)").font(.system(size:12,weight:.semibold,design:.rounded))
                        RoundedRectangle(cornerRadius:4).fill(i == 5 ? Color.moss : Color(rgb:0xA1CCB8))
                            .frame(width:28,height:max(2,CGFloat(count)*(chartHeight-36)/31))
                        Text("\(Day.num(month,.month))月").font(.system(size:12)).foregroundStyle(Color.soft)
                    }.frame(maxWidth:.infinity)
                }
            }.frame(height:chartHeight,alignment:.bottom)
            Spacer(minLength:0)
        }.padding(.horizontal,14).frame(height:height)
    }
}
