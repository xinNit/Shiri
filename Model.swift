import Foundation
import Combine

enum Day {
    static var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
    static func start(_ d: Date) -> Date { cal.startOfDay(for:d) }
    static func month(_ d: Date) -> Date { cal.dateInterval(of:.month,for:d)!.start }
    static func add(_ d: Date, _ n: Int, _ unit: Calendar.Component = .day) -> Date {
        cal.date(byAdding: unit, value:n, to:d)!
    }
    static func num(_ d: Date, _ unit: Calendar.Component = .day) -> Int { cal.component(unit,from:d) }
    static func key(_ d: Date) -> String {
        String(format:"%04d-%02d-%02d",num(d,.year),num(d,.month),num(d))
    }
    static func date(_ s: String) -> Date? {
        let v = s.split(separator:"-").compactMap { Int($0) }
        guard v.count == 3, (1...9999).contains(v[0]), (1...12).contains(v[1]), (1...31).contains(v[2]) else { return nil }
        return cal.date(from:DateComponents(year:v[0],month:v[1],day:v[2]))
    }
    static func offset(_ d: Date) -> Int { (num(d,.weekday)+5)%7 }
    static func count(_ m: Date) -> Int { cal.range(of:.day,in:.month,for:m)!.count }
}

struct Habit: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var icon: String
    var created: String
    var marks = Set<String>()
    var first: String { min(created,marks.min() ?? created) }
    func stats(_ today: Date) -> (total:Int,current:Int,best:Int) {
        let cutoff = Day.key(today)
        let list = marks.filter{$0 <= cutoff}.sorted()
        var previous = "", run = 0, best = 0
        for value in list {
            guard let date = Day.date(value) else { continue }
            run = previous == Day.key(Day.add(date,-1)) ? run+1 : 1
            previous = value
            best = max(run,best)
        }
        return (list.count, previous >= Day.key(Day.add(today,-1)) ? run : 0, best)
    }
    func monthCount(_ month: Date, _ today: Date) -> (done:Int,possible:Int,percent:Int) {
        let start = Day.month(month)
        let end = min(today,Day.add(start,Day.count(start)-1))
        let firstDay = max(start,Day.date(first) ?? start)
        let possible = max(0,(Day.cal.dateComponents([.day],from:firstDay,to:end).day ?? 0)+1)
        let lo = Day.key(start), hi = Day.key(end)
        let done = marks.filter{ $0 >= lo && $0 <= hi }.count
        return (done,possible,Int((100.0*Double(done)/Double(max(1,possible))).rounded()))
    }
}

struct Book: Codable, Equatable {
    var habits: [Habit]
    var selected: UUID
    var index: Int { habits.firstIndex{$0.id == selected} ?? 0 }
    var current: Habit { habits[index] }
    init(today: Date) {
        let h = Habit(name:"每日学习",icon:"book.closed.fill",created:Day.key(today))
        habits = [h]; selected = h.id
    }
    func valid() -> Bool {
        habits.contains{$0.id == selected} && Set(habits.map(\.id)).count == habits.count &&
        habits.allSatisfy { h in
            !h.name.isEmpty && h.marks.union([h.created]).allSatisfy { s in
                Day.date(s).map{Day.key($0)==s} == true
            }
        }
    }
}

final class Store: ObservableObject {
    static let file = FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0]
        .appendingPathComponent("Shiri/records.json")
    @Published private(set) var book: Book
    @Published private(set) var today: Date
    @Published var month: Date
    @Published var insights = false
    @Published var error: String?
    private let file: URL?
    private var undoBook: Book?
    var canUndo: Bool { undoBook != nil }
    var habit: Habit { book.current }
    var checked: Bool { habit.marks.contains(Day.key(today)) }
    private let clock: () -> Date
    init(at file: URL?, clock:@escaping () -> Date = Date.init) throws {
        self.clock = clock
        let now = clock()
        self.file = file
        today = Day.start(now)
        month = Day.month(now)
        if let file, FileManager.default.fileExists(atPath:file.path) {
            book = try JSONDecoder().decode(Book.self,from:Data(contentsOf:file))
            guard book.valid() else { throw CocoaError(.fileReadCorruptFile) }
        } else {
            book = Book(today:now)
            if file != nil { try save(book) }
        }
    }
    func data(_ value:Book) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted,.sortedKeys]
        return try encoder.encode(value)
    }
    private func save(_ value:Book) throws {
        guard let file else { return }
        try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
        if FileManager.default.fileExists(atPath:file.path) {
            try Data(contentsOf:file).write(to:file.appendingPathExtension("bak"),options:.atomic)
        }
        try data(value).write(to:file,options:.atomic)
    }
    @discardableResult private func commit(_ value:Book, undoable:Bool = true) -> Bool {
        do {
            try save(value)
            if undoable { undoBook = book }
            book = value
            error = nil
            return true
        } catch {
            self.error = "保存失败，记录未更改。请检查磁盘空间和权限。"
            return false
        }
    }
    func undo() {
        if let old = undoBook, commit(old,undoable:false) { undoBook = nil }
    }
    func refresh() {
        let next = Day.start(clock())
        if next != today {
            if month == Day.month(today) || month > next { month = Day.month(next) }
            today = next
        }
    }
    func toggleToday() {
        refresh()
        guard !insights, month == Day.month(today) else { return }
        var b = book
        let i = b.index, key = Day.key(today)
        if !b.habits[i].marks.insert(key).inserted { b.habits[i].marks.remove(key) }
        // A prior snapshot must never restore a cancelled check-in or roll back later marks.
        if commit(b,undoable:false) { undoBook = nil }
    }
    func select(_ id:UUID) {
        guard book.habits.contains(where:{$0.id == id}) else { return }
        var b = book; b.selected = id
        commit(b,undoable:false)
    }
    func edit(name:String,icon:String,new:Bool) -> Bool {
        let title = name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 16 else { return false }
        var b = book
        if new {
            let h = Habit(name:title,icon:icon,created:Day.key(today))
            b.habits.append(h); b.selected = h.id
        } else {
            let i = b.index
            b.habits[i].name = title; b.habits[i].icon = icon
        }
        return commit(b)
    }
    func deleteCurrent() {
        guard book.habits.count > 1 else { return }
        var b = book
        b.habits.remove(at:b.index); b.selected = b.habits[0].id
        commit(b)
    }
}
