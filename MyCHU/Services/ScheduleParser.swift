// Ported from MyCHU ShuweiScheduleParser (MPL-2.0).
import Foundation

enum ImportFailure: LocalizedError {
    case message(String)
    var errorDescription: String? { if case .message(let text) = self { return text }; return nil }
}

enum ScheduleParser {
    /// EAMS indexes activities by weekday * unitCount + period. Valid-week
    /// bitmap bit 0 is reserved. Disjoint periods must remain separate lessons.
    static func parse(_ data: Data) throws -> [Course] {
        let object = try JSONSerialization.jsonObject(with: data)
        if let text = object as? String, let nested = text.data(using: .utf8) { return try parse(nested) }
        guard let root = object as? [String: Any], let cells = root["activities"] as? [Any] else {
            throw ImportFailure.message("未找到 EAMS table0.activities。请在教务网站打开“我的课表”并完成查询。")
        }
        let units = (root["unitCount"] as? Int) ?? (root["unitCount"] as? String).flatMap(Int.init) ?? (cells.count % 7 == 0 ? cells.count / 7 : 11)
        guard (1...24).contains(units), cells.count <= 7 * 24 else {
            throw ImportFailure.message("课表节次格式无效。")
        }
        struct Group { var course: Course; var periods: Set<Int> }
        var groups: [String: Group] = [:]
        for (index, cell) in cells.enumerated() {
            guard index / units < 7, let activities = cell as? [[String: Any]] else { continue }
            let weekday = index / units + 1, period = index % units + 1
            for activity in activities {
                func text(_ key: String) -> String {
                    guard let value = activity[key], !(value is NSNull) else { return "" }
                    return String(describing: value).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                let name = text("courseName")
                guard !name.isEmpty else { continue }
                let rawWeeks = text("vaildWeeks")
                let weeks = parseWeeks(rawWeeks)
                guard !weeks.isEmpty else {
                    throw ImportFailure.message("课程“\(name)”没有可识别的周次。请检查教务页面后重试，或手动添加课程。")
                }
                let room = text("roomName").isEmpty ? text("roomId") : text("roomName")
                let key = [text("courseId"), text("lessonNo"),name,text("teacherName"),room,String(weekday),rawWeeks].joined(separator: "|")
                let course = Course(name: name,teacher: text("teacherName"),room: room,
                    weekday: weekday,startPeriod: period,endPeriod: period,weeks: weeks,
                    colorIndex: groups.count % 6,code: text("lessonNo"))
                if groups[key] == nil { groups[key] = Group(course: course, periods: []) }
                groups[key]!.periods.insert(period)
            }
        }
        var courses: [Course] = []
        for key in groups.keys.sorted() {
            let group = groups[key]!
            let periods = group.periods.sorted()
            guard let first = periods.first else { continue }
            var start = first, end = first
            func appendSegment() throws {
                guard start <= 11, end <= 11 else {
                    throw ImportFailure.message("课表包含第 12 节或更高节次；当前作息表仅支持 1–11 节。")
                }
                var course = group.course
                course.startPeriod = start; course.endPeriod = end
                course.colorIndex = courses.count % 6
                courses.append(course)
            }
            for period in periods.dropFirst() {
                if period == end + 1 { end = period }
                else { try appendSegment(); start = period; end = period }
            }
            try appendSegment()
        }
        return courses.sorted { ($0.weekday,$0.startPeriod,$0.name) < ($1.weekday,$1.startPeriod,$1.name) }
    }

    static func parseWeeks(_ source: String) -> [Int] {
        let value = source.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return [] }
        if value.allSatisfy({ $0 == "0" || $0 == "1" }) {
            return value.enumerated().compactMap { index, bit in
                index > 0 && index <= 53 && bit == "1" ? index : nil
            }
        }
        var weeks = Set<Int>()
        for component in value.components(separatedBy: CharacterSet(charactersIn: ",，、;； ")) where !component.isEmpty {
            let numbers = component.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
            if numbers.count == 2 && (component.contains("-") || component.contains("–") || component.contains("~")) {
                if (1...53).contains(numbers[0]), (numbers[0]...53).contains(numbers[1]) {
                    weeks.formUnion(numbers[0]...numbers[1])
                }
            } else { weeks.formUnion(numbers.filter { (1...53).contains($0) }) }
        }
        return weeks.sorted()
    }
}
