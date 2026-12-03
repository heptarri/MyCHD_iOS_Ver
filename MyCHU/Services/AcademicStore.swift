import Foundation
import Observation

@MainActor @Observable
final class AcademicStore {
    private(set) var data = AcademicData()
    private(set) var storageError: String?
    private(set) var isDemo = false
    private var personalData: AcademicData?
    private let file: URL

    init(file: URL? = nil) {
        self.file = file ?? URL.documentsDirectory.appending(path: "academic-data.json")
        do {
            if FileManager.default.fileExists(atPath: self.file.path) {
                let value = try JSONDecoder().decode(AcademicData.self, from: Data(contentsOf: self.file))
                try Self.validate(value)
                data = value
            }
        } catch { storageError = "无法读取本地数据，原文件已保留：\(error.localizedDescription)" }
    }
    static func validate(_ value: AcademicData) throws {
        guard value.schemaVersion == 1, value.courses.count <= 500,
              value.grades.count <= 5000, value.exams.count <= 500,
              value.semesterStart.timeIntervalSince1970.isFinite else {
            throw ImportFailure.message("文件版本或数据数量不受支持。")
        }
        for course in value.courses {
            guard !course.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  course.name.count <= 200, (1...7).contains(course.weekday),
                  (1...11).contains(course.startPeriod), (course.startPeriod...11).contains(course.endPeriod),
                  !course.weeks.isEmpty, course.weeks.allSatisfy({ (1...53).contains($0) }) else {
                throw ImportFailure.message("课程名称、日期、节次或周次无效。")
            }
        }
        guard Set(value.courses.map(\.id)).count == value.courses.count,
              Set(value.grades.map(\.id)).count == value.grades.count,
              Set(value.exams.map(\.id)).count == value.exams.count else {
            throw ImportFailure.message("文件包含重复标识。")
        }
    }
    private func commit(_ updated: AcademicData) throws {
        try Self.validate(updated)
        if !isDemo {
            let encoded = try JSONEncoder().encode(updated)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),withIntermediateDirectories: true)
            try encoded.write(to: file, options: [.atomic,.completeFileProtection])
        }
        data = updated
        storageError = nil
    }
    func configure(start: Date, south: Bool) throws {
        var updated = data
        updated.semesterStart = AcademicClock.monday(containing: start)
        updated.southCampus = south
        try commit(updated)
    }
    func saveCourse(_ course: Course) throws {
        var updated = data
        if let index = updated.courses.firstIndex(where: { $0.id == course.id }) { updated.courses[index] = course }
        else { updated.courses.append(course) }
        try commit(updated)
    }
    func deleteCourse(_ id: UUID) throws {
        var updated = data; updated.courses.removeAll { $0.id == id }; try commit(updated)
    }
    func importCourses(_ courses: [Course]) throws {
        guard !isDemo else { throw ImportFailure.message("请先在设置中退出演示模式，再导入个人课表。") }
        guard !courses.isEmpty else { throw ImportFailure.message("当前页面没有可导入的课程，已有课表未被修改。") }
        var updated = data
        // The server snapshot replaces the complete timetable for the selected semester.
        updated.courses = courses
        updated.lastImport = Date()
        try commit(updated)
    }
    // The JavaScript bridge expands merged cells. Use the same normalized leaf
    // header for readiness detection and importing, including graduate aliases.
    static func tableHeader(in rows: [[String]], kind: CampusService.Capture) -> Int? {
        guard kind != .schedule else { return nil }
        let candidates = rows.indices.filter { index in
            let headers = rows[index].map(normalizeHeader)
            let name = headers.contains("课程名称") || headers.contains("课程名")
            let detail = kind == .grades
                ? headers.contains { ["最终", "最终成绩", "总评", "总评成绩", "成绩"].contains($0) }
                : headers.contains { ["考试日期", "考试时间", "日期", "时间"].contains($0) }
            return name && detail
        }
        return candidates.last
    }
    static func normalizeHeader(_ text: String) -> String {
        text.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
    }
    static func isRecordName(_ text: String) -> Bool {
        let name = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !name.isEmpty && !["课程名称", "课程名", "合计", "总计"].contains(normalizeHeader(name)) &&
            name.range(of: "^(暂无|没有符合|无符合|没有查询到|未查询到|无考试安排)", options: .regularExpression) == nil
    }
    func importTables(_ tables: [[[String]]], kind: CampusService.Capture, allowVerifiedEmpty: Bool = false) throws -> Int {
        guard !isDemo else { throw ImportFailure.message("请先退出演示模式，再导入个人数据。") }
        guard kind != .schedule else { throw ImportFailure.message("课表需要使用课程快照导入。") }
        var updated = data
        var recognized = false
        var grades: [Grade] = []
        var exams: [Exam] = []
        for rows in tables {
            guard let headerIndex = Self.tableHeader(in: rows, kind: kind) else { continue }
            recognized = true
            let headers = rows[headerIndex].map(Self.normalizeHeader)
            for row in rows.dropFirst(headerIndex + 1) {
                func value(_ names: [String]) -> String {
                    for name in names {
                        if let index = headers.firstIndex(of: name), index < row.count {
                            return row[index].trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    }
                    return ""
                }
                let name = value(["课程名称", "课程名"])
                guard Self.isRecordName(name) else { continue }
                if kind == .grades {
                    let score = value(["最终", "最终成绩", "总评成绩", "成绩", "总评"])
                    let combinedTerm = value(["学年学期"])
                    let separateTerm = [value(["学年度", "学年", "开课学年"]), value(["学期", "开课学期"])].filter { !$0.isEmpty }.joined(separator: " ")
                    var components: [String: String] = [:]
                    for key in ["平时", "平时成绩", "期中", "期中成绩", "期末", "期末成绩", "总评", "总评成绩", "实验", "实验成绩", "补考成绩"] {
                        let item = value([key])
                        if !item.isEmpty { components[key] = item }
                    }
                    grades.append(Grade(name: name, term: combinedTerm.isEmpty ? separateTerm : combinedTerm,
                                        score: score.isEmpty ? "未发布" : score, credits: value(["学分"]), point: value(["绩点"]),
                                        category: value(["课程类别", "课程性质"]), courseCode: value(["课程代码", "课程编号"]),
                                        teacher: value(["任课教师", "教师"]), components: components))
                } else {
                    exams.append(Exam(name: name, dateText: value(["考试日期", "考试时间", "日期", "时间"]),
                                      timeText: value(["考试安排", "考试时段"]), room: value(["考试地点", "考场", "地点", "考试教室"]),
                                      seat: value(["考场座位号", "座位号"]), examType: value(["考试类别"]),
                                      status: value(["考试情况"]), note: value(["其它说明", "备注"])))
                }
            }
        }
        let count = kind == .grades ? grades.count : exams.count
        guard count > 0 || (allowVerifiedEmpty && recognized) else {
            throw ImportFailure.message("当前页面未找到可识别的记录，已有数据未修改。请在学校网页完成查询后重试。")
        }
        if kind == .grades { updated.grades = grades } else { updated.exams = exams }
        updated.lastImport = Date()
        try commit(updated)
        return count
    }
    func importFile(_ url: URL) throws {
        let permitted = url.startAccessingSecurityScopedResource()
        defer { if permitted { url.stopAccessingSecurityScopedResource() } }
        let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        guard size < 5_000_000 else { throw ImportFailure.message("导入文件不能大于 5 MB。") }
        let bytes = try Data(contentsOf: url)
        if let archive = try? JSONDecoder().decode(AcademicData.self,from: bytes) {
            guard !isDemo else { throw ImportFailure.message("请先退出演示模式。") }
            try commit(archive)
        } else { try importCourses(ScheduleParser.parse(bytes)) }
    }
    func clear() throws { try commit(AcademicData()) }
    func occurrences(on date: Date) -> [CourseOccurrence] {
        AcademicClock.occurrences(data.courses,on: date,start: data.semesterStart,south: data.southCampus)
    }
    func toggleDemo(_ enabled: Bool) {
        guard enabled != isDemo else { return }
        if enabled {
            personalData = data; isDemo = true
            let monday = AcademicClock.monday(containing: Date())
            data = AcademicData(courses: [
                Course(name: "高等数学 · 示例",teacher: "示例教师",room: "WH1101",weekday: AcademicClock.weekday(Date()),startPeriod: 1,endPeriod: 2,weeks: Array(1...18)),
                Course(name: "大学物理 · 示例",teacher: "示例教师",room: "WX3201",weekday: AcademicClock.weekday(Date()),startPeriod: 5,endPeriod: 6,weeks: Array(1...16),colorIndex: 1),
                Course(name: "程序设计 · 示例",teacher: "示例教师",room: "计算机实验室",weekday: AcademicClock.weekday(AcademicClock.day(Date(),adding: 1)),startPeriod: 3,endPeriod: 4,weeks: Array(1...18),colorIndex: 2)
            ],grades: [Grade(name: "高等数学 · 示例",term: "示例学期",score: "92",credits: "5",point: "4.2",category: "必修")],semesterStart: monday)
        } else { isDemo = false; data = personalData ?? AcademicData(); personalData = nil }
    }
}
