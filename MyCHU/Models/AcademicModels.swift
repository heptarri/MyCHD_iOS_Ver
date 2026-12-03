import Foundation

struct Course: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var teacher = ""
    var room = ""
    /// Monday = 1. Academic time uses Asia/Shanghai independently of device zone.
    var weekday: Int
    var startPeriod: Int
    var endPeriod: Int
    var weeks: [Int]
    var colorIndex = 0
    var code = ""

    var periodText: String { "第 \(startPeriod)–\(endPeriod) 节" }
    var weekText: String {
        if weeks.isEmpty { return "未提供周次" }
        if weeks == Array((weeks.min() ?? 1)...(weeks.max() ?? 1)) {
            return "第 \(weeks.first!)–\(weeks.last!) 周"
        }
        return "第 " + weeks.map(String.init).joined(separator: "、") + " 周"
    }
    func occurs(on date: Date, semesterStart: Date) -> Bool {
        AcademicClock.weekday(date) == weekday && weeks.contains(AcademicClock.week(date, start: semesterStart))
    }
    var fingerprint: String {
        [name, teacher, room, String(weekday), String(startPeriod), String(endPeriod), weeks.map(String.init).joined(separator: ",")].joined(separator: "|")
    }
}

struct Grade: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var term: String
    var score: String
    var credits: String
    var point: String
    var category: String
    var courseCode: String? = nil
    var teacher: String? = nil
    var components: [String: String]? = nil
}

struct Exam: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var dateText: String
    var timeText: String
    var room: String
    var seat: String
    var examType: String? = nil
    var status: String? = nil
    var note: String? = nil
    var date: Date? { AcademicClock.parseExam(dateText + " " + timeText) }
}

struct AcademicData: Codable {
    var schemaVersion = 1
    var courses: [Course] = []
    var grades: [Grade] = []
    var exams: [Exam] = []
    var semesterStart = AcademicClock.monday(containing: Date())
    var southCampus = false
    var lastImport: Date?
}

struct CourseOccurrence: Identifiable {
    let course: Course
    let date: Date
    let start: Date
    let end: Date
    var id: String { course.id.uuidString + String(start.timeIntervalSince1970) }
}

enum AcademicClock {
    static var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        value.firstWeekday = 2
        return value
    }
    static func monday(containing date: Date) -> Date {
        let day = calendar.startOfDay(for: date)
        return calendar.date(byAdding: .day, value: -(weekday(date) - 1), to: day)!
    }
    static func weekday(_ date: Date) -> Int { (calendar.component(.weekday, from: date) + 5) % 7 + 1 }
    static func week(_ date: Date, start: Date) -> Int {
        let days = calendar.dateComponents([.day], from: monday(containing: start), to: calendar.startOfDay(for: date)).day ?? 0
        return Int(floor(Double(days) / 7)) + 1
    }
    static func day(_ date: Date, adding days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: date)! }
    static func at(_ date: Date, minute: Int) -> Date {
        calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: date)!
    }
    static func period(_ number: Int, south: Bool = false) -> (start: Int, end: Int) {
        let north = [(510,555),(560,605),(625,670),(675,720),(840,885),(890,935),(955,1000),(1005,1050),(1140,1185),(1190,1235),(1240,1285)]
        let southTimes = [(480,525),(535,580),(610,655),(665,710),(840,885),(895,940),(960,1005),(1015,1060),(1140,1185),(1195,1240),(1250,1295)]
        let times = south ? southTimes : north
        return times[min(max(number,1),11)-1]
    }
    static func timeText(_ minute: Int) -> String { String(format: "%02d:%02d", minute/60, minute%60) }
    static func occurrences(_ courses: [Course], on date: Date, start: Date, south: Bool) -> [CourseOccurrence] {
        courses.filter { $0.occurs(on: date, semesterStart: start) }.map {
            CourseOccurrence(course: $0, date: date,
                start: at(date, minute: period($0.startPeriod,south: south).start),
                end: at(date, minute: period($0.endPeriod,south: south).end))
        }.sorted { $0.start < $1.start }
    }
    static func parseExam(_ text: String) -> Date? {
        let pattern = #"(\d{4})[-/.年](\d{1,2})[-/.月](\d{1,2})日?.*?(\d{1,2}):(\d{2})"#
        guard let match = text.range(of: pattern, options: .regularExpression) else { return nil }
        let nums = String(text[match]).components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
        guard nums.count >= 5,
              (1...12).contains(nums[1]), (1...31).contains(nums[2]),
              (0...23).contains(nums[3]), (0...59).contains(nums[4]) else { return nil }
        let components = DateComponents(year: nums[0], month: nums[1], day: nums[2], hour: nums[3], minute: nums[4])
        guard let date = calendar.date(from: components),
              calendar.dateComponents([.year, .month, .day, .hour, .minute], from: date) == components else { return nil }
        return date
    }
}
