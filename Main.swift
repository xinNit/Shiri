import AppKit
import SwiftUI
import ServiceManagement

final class Host: NSHostingView<ScaledCard> {
    override func acceptsFirstMouse(for event:NSEvent?) -> Bool { true }
}
@main
@MainActor
final class AppDelegate:NSObject,NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
    var card:NSPanel!
    private var overview:OverviewVisibility?
    var store:Store!
    var status:NSStatusItem!
    let defaults = UserDefaults.standard
    let testing = CommandLine.arguments.contains("--demo")
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate){app.run()}
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        if !testing, let id = Bundle.main.bundleIdentifier,
            let other = NSRunningApplication.runningApplications(withBundleIdentifier:id)
                .first(where: {$0.processIdentifier != ProcessInfo.processInfo.processIdentifier}) {
            other.activate(options:[])
            NSApp.terminate(nil); return
        }
        do {
            if testing {
                let end = Day.date("2026-12-21")!
                var simulatedDay = Day.add(end,-167)
                store = try Store(at:nil,clock:{ simulatedDay })
                for i in (1...167).reversed() where i < 7 || (i*31+i/8)%13 < 7 {
                    simulatedDay = Day.add(end,-i)
                    store.toggleToday()
                }
                simulatedDay = end
                store.refresh()
            } else {
                store = try Store(at:Store.file)
            }
        } catch {
            alert("无法读取打卡记录","原文件已保留。请检查 \(Store.file.path) 及同目录的 .bak 备份。\n\(error.localizedDescription)")
            NSApp.terminate(nil); return
        }
        card = NSPanel(contentRect:NSRect(x:0,y:0,width:350,height:512),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        card.title = "拾日"
        card.isReleasedWhenClosed = false
        card.isOpaque = false
        card.backgroundColor = .clear
        card.hasShadow = true
        card.hidesOnDeactivate = false
        card.isMovable = true
        // Transient windows are swept offscreen by Show Desktop as well.
        card.collectionBehavior = [.canJoinAllSpaces,.stationary,.ignoresCycle]
        let host = Host(rootView:ScaledCard(card:Card(store:store,menu:{ [weak self] habits in
            guard let self else {return}
            self.makeMenu(habits).popUp(positioning:nil,at:NSEvent.mouseLocation,in:nil)
        })))
        host.sizingOptions = []
        let container = NSView(frame:card.frame)
        host.frame = container.bounds
        host.autoresizingMask = [.width,.height]
        container.addSubview(host)
        Grip.install(on:container)
        card.contentView = container
        position()
        setLevel()
        card.delegate = self
        overview = OverviewVisibility(panel:card)
        card.orderFrontRegardless()
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.image = NSImage(systemSymbolName:"calendar.badge.checkmark",accessibilityDescription:"拾日") ?? NSImage(systemSymbolName:"checkmark.circle",accessibilityDescription:"拾日")
        status.button?.toolTip = "拾日 · 习惯打卡"
        status.menu = NSMenu()
        status.menu?.delegate = self
        if !testing {
            Timer.scheduledTimer(withTimeInterval:30,repeats:true){[weak self] _ in
                Task { @MainActor in self?.store.refresh() }
            }
            NSWorkspace.shared.notificationCenter.addObserver(self,selector:#selector(wake),name:NSWorkspace.didWakeNotification,object:nil)
            NotificationCenter.default.addObserver(self,selector:#selector(wake),name:.NSCalendarDayChanged,object:nil)
        }
    }
    @objc func wake() { store.refresh() }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        if card != nil { position() }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        card?.orderFrontRegardless()
        return true
    }
    func setLevel() {
        card.level = defaults.bool(forKey:"float") ? .floating :
            NSWindow.Level(rawValue:Int(CGWindowLevelForKey(.desktopIconWindow))+3)
    }
    func position(reset:Bool = false) {
        guard let main = NSScreen.main else { return }
        let old = reset ? nil : defaults.string(forKey:"position").map(NSPointFromString)
        let width = defaults.object(forKey:"width") as? Double ?? 350
        let screen = old.flatMap { pt in NSScreen.screens.first { $0.frame.contains(pt) } } ?? main
        let area = screen.visibleFrame
        // Version 1.1 stored only width; preserve the previous aspect ratio on first launch.
        let height = defaults.object(forKey:"height") as? Double ?? (width*512/350).rounded()
        let size = CardSize.fit(CGSize(width:width,height:height),on:area)
        let origin = old ?? NSPoint(x:area.minX+min(380,max(0,area.width-size.width-8)), y:area.maxY-size.height-16)
        card.setFrame(CardSize.contained(NSRect(origin:origin,size:size),in:area),display:true)
    }
    func windowDidResize(_ notification:Notification) {
        if !testing {
            defaults.set(Double(card.frame.height),forKey:"height")
            defaults.set(Double(card.frame.width),forKey:"width")
            defaults.set(NSStringFromPoint(card.frame.origin),forKey:"position")
        }
    }
    @objc func originalSize() {
        guard let area = card.screen?.visibleFrame else {return}
        let size = CardSize.fit(CardSize.original,on:area)
        let origin = NSPoint(x:card.frame.minX,y:card.frame.maxY-size.height)
        card.setFrame(CardSize.contained(NSRect(origin:origin,size:size),in:area),display:true)
        card.orderFrontRegardless()
    }
    func windowDidMove(_ notification:Notification) {
        if !testing { defaults.set(NSStringFromPoint(card.frame.origin),forKey:"position") }
    }
    func menuNeedsUpdate(_ menu:NSMenu) {
        let template = makeMenu(false,statusMenu:true)
        menu.removeAllItems()
        for item in template.items { template.removeItem(item);menu.addItem(item) }
    }
    func makeMenu(_ habitsOnly:Bool,statusMenu:Bool = false) -> NSMenu {
        let menu = NSMenu()
        func add(_ title:String,_ action:Selector,_ tag:Int = 0,_ checked:Bool = false) {
            let item = menu.addItem(withTitle:title,action:action,keyEquivalent:"")
            item.tag = tag;item.target = self;item.state = checked ? .on : .off
        }
        if statusMenu {
            add(card.isVisible ? "隐藏桌面卡片" : "显示桌面卡片",#selector(visibility))
            add("查看统计",#selector(showStats))
            menu.addItem(.separator())
        }
        for (i,h) in store.book.habits.enumerated() {
            add(h.name,#selector(choose(_:)),i,h.id == store.habit.id)
            menu.items.last?.image = NSImage(systemSymbolName:h.icon,accessibilityDescription:nil)
        }
        menu.addItem(.separator())
        add("新建习惯…",#selector(edit(_:)),1)
        add("编辑当前习惯…",#selector(edit(_:)))
        if store.book.habits.count > 1 { add("删除当前习惯…",#selector(remove)) }
        if habitsOnly { return menu }
        if store.canUndo { add("撤销上次习惯更改",#selector(undo)) }
        menu.addItem(.separator())
        add("导出全部记录…",#selector(export))
        add("固定在最前面",#selector(pin),0,defaults.bool(forKey:"float"))
        add("恢复默认大小",#selector(originalSize))
        add("重置卡片位置",#selector(reset))
        if !testing { add("登录时自动启动",#selector(login),0,SMAppService.mainApp.status == .enabled) }
        add("使用说明",#selector(help))
        menu.addItem(.separator())
        add("退出拾日",#selector(quit))
        return menu
    }
    @objc func undo() { store.undo() }
    @objc func visibility() { if card.isVisible {card.orderOut(nil)} else {card.orderFrontRegardless()} }
    @objc func showStats() { store.insights = true;card.orderFrontRegardless() }
    @objc func choose(_ item:NSMenuItem) { store.select(store.book.habits[item.tag].id);card.orderFrontRegardless() }
    @objc func pin() {
        defaults.set(!defaults.bool(forKey:"float"),forKey:"float");setLevel();card.orderFrontRegardless()
    }
    @objc func reset() { position(reset:true);card.orderFrontRegardless() }
    @objc func login() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled { try service.unregister() }
            else if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            else {
                try service.register()
                if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
            }
        } catch { alert("未能更改登录项","请在系统设置 → 通用 → 登录项与扩展中手动添加或移除「拾日」。") }
    }
    @objc func quit() { NSApp.terminate(nil) }
    func alert(_ title:String,_ info:String) {
        NSApp.activate(ignoringOtherApps:true)
        let a = NSAlert();a.messageText = title;a.informativeText = info;a.addButton(withTitle:"知道了")
        a.window.level = .modalPanel
        a.runModal()
    }
    @objc func help() {
        alert("拾日 · 每天留下一点绿","金色圆圈是今天。日期仅供查看。点「今日打卡」记录今天，点「今日已打卡」取消当天记录。拖动山景移动卡片，拖动左右边调宽度，上下边调高度，四角自由调整宽高。\n\n点习惯名切换或新建习惯。点柱状图查看统计。今天未打卡时，连续天数计算到昨天。月完成率从创建或首次补打中较早的日期算起，最多算到今天。\n\n记录仅保存在本机。菜单栏日历图标可以显示卡片、重置位置或退出。")
    }
    @objc func remove() {
        NSApp.activate(ignoringOtherApps:true)
        let a = NSAlert()
        a.messageText = "删除「\(store.habit.name)」？"
        a.informativeText = "这个习惯的 \(store.habit.marks.count) 天记录也将被删除。"
        a.addButton(withTitle:"取消");a.addButton(withTitle:"删除").hasDestructiveAction = true
        a.window.level = .modalPanel
        if a.runModal() == .alertSecondButtonReturn { store.deleteCurrent() }
    }
    @objc func edit(_ item:NSMenuItem) {
        NSApp.activate(ignoringOtherApps:true)
        let new = item.tag == 1, h = store.habit
        let a = NSAlert()
        a.messageText = new ? "新建习惯" : "编辑习惯"
        a.informativeText = "输入习惯名称（最多 16 个字），再选一个图标。"
        let field = NSTextField(string:new ? "" : h.name)
        field.placeholderString = "例如：写论文、跑步、早睡"
        field.frame = NSRect(x:0,y:40,width:279,height:26)
        let picker = NSPopUpButton(frame:NSRect(x:0,y:0,width:160,height:30))
        let icons = ["book.closed.fill","pencil","figure.run","dumbbell.fill","cup.and.saucer.fill","drop.fill","moon.stars.fill","leaf.fill","music.note","heart.fill","sun.max.fill","checkmark.seal.fill"]
        picker.addItems(withTitles:["阅读","写作","跑步","健身","休息","喝水","睡眠","自然","音乐","健康","早起","目标"])
        for (i,s) in icons.enumerated() { picker.item(at:i)?.image = NSImage(systemSymbolName:s,accessibilityDescription:nil) }
        picker.selectItem(at:new ? 0 : icons.firstIndex(of:h.icon) ?? 0)
        let view = NSView(frame:NSRect(x:0,y:0,width:280,height:70))
        view.addSubview(field);view.addSubview(picker);a.accessoryView = view
        a.addButton(withTitle:"保存"); a.addButton(withTitle:"取消").keyEquivalent = "\u{1b}"
        a.window.initialFirstResponder = field;a.window.level = .modalPanel
        while a.runModal() == .alertFirstButtonReturn {
            let name = field.stringValue.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !name.isEmpty,name.count <= 16,!store.book.habits.contains(where:{$0.name == name && (new || $0.id != h.id)}) else {
                a.informativeText = "请填写 1 至 16 个字，名称不能重复。";continue
            }
            store.refresh()
            if store.edit(name:name,icon:icons[picker.indexOfSelectedItem],new:new) {
                store.month = Day.month(store.today);store.insights = false;card.orderFrontRegardless()
            }
            break
        }
    }
    @objc func export() {
        NSApp.activate(ignoringOtherApps:true)
        let panel = NSSavePanel();panel.nameFieldStringValue = "拾日-\(Day.key(store.today)).json"
        panel.level = .modalPanel
        if panel.runModal() == .OK,let url = panel.url {
            do { try store.data(store.book).write(to:url,options:.atomic) }
            catch { alert("导出失败",error.localizedDescription) }
        }
    }
}
