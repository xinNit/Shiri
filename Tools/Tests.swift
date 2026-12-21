import Foundation
@main struct Tests {
    static func main() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at:root) }
        let file = root.appendingPathComponent("test.json")
        let t = Day.date("2024-03-01")!
        var now = Day.add(t,-2)
        let s = try Store(at:file,clock:{ now })
        precondition(Day.count(Day.add(t,-1)) == 29 && Day.offset(t) == 4)
        precondition(s.habit.monthCount(t,t) == (0,1,0))
        s.toggleToday()
        now = Day.add(t,-1)
        s.toggleToday()
        now = t
        s.refresh()
        precondition(s.habit.stats(t) == (2,2,2))
        s.month = Day.month(Day.add(t,-1))
        s.toggleToday()
        precondition(s.habit.stats(t) == (2,2,2))
        s.month = t
        s.insights = true
        s.toggleToday()
        precondition(!s.checked)
        s.insights = false
        s.toggleToday()
        precondition(s.habit.stats(t) == (3,3,3))
        precondition(s.habit.monthCount(Day.add(t,-1),t) == (2,2,100))
        precondition(s.habit.monthCount(t,t) == (1,1,100))
        s.toggleToday()
        s.undo()
        precondition(!s.checked && !s.canUndo && s.habit.stats(t) == (2,2,2))
        s.toggleToday()
        let old = s.habit
        precondition(s.edit(name:"写作",icon:"pencil",new:true))
        precondition(s.habit.marks.isEmpty)
        s.toggleToday()
        let disk = try Store(at:file,clock:{ now })
        precondition(disk.book == s.book)
        disk.deleteCurrent()
        precondition(disk.habit == old)
        disk.undo()
        precondition(disk.book == s.book)
        disk.select(old.id)
        now = Day.add(t,2)
        disk.refresh()
        precondition(disk.habit.stats(disk.today) == (3,0,3))
        precondition(disk.habit.monthCount(t,disk.today) == (1,3,33))
        now = Day.date("2024-12-31")!
        disk.toggleToday()
        now = Day.date("2025-01-01")!
        disk.toggleToday()
        precondition(disk.month == disk.today)
        precondition(disk.habit.stats(disk.today) == (5,2,3))
        let previous = try JSONDecoder().decode(Book.self,from:Data(contentsOf:file.appendingPathExtension("bak")))
        precondition(previous.current.marks.count == 4)
        try Data("bad".utf8).write(to:file)
        do { _ = try Store(at:file);fatalError("Corrupt data accepted") } catch {}
        print("PASS: calendar, streaks, editing, undo, multi-habit, persistence, rollover, backup, corrupt file")
    }
}
