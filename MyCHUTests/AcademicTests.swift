import XCTest
@testable import MyCHU

final class AcademicTests: XCTestCase {
    @MainActor func testVerifiedEmptyExamsClearCacheButInvalidResponsePreservesIt() throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AcademicStore(file: directory.appending(path: "data.json"))
        let populated = [[["课程名称","考试日期","考试安排","考试地点","考场座位号"],
                          ["数据结构","2026-12-20","09:00–11:00","WH1101","12"]]]
        XCTAssertEqual(try store.importTables(populated,kind: .exams),1)
        XCTAssertThrowsError(try store.importTables([[["统一身份认证"]]],kind: .exams,allowVerifiedEmpty: true))
        XCTAssertEqual(store.data.exams.count,1)
        let empty = [[["课程名称","考试日期","考场座位号"]]]
        XCTAssertEqual(try store.importTables(empty,kind: .exams,allowVerifiedEmpty: true),0)
        XCTAssertTrue(store.data.exams.isEmpty)
        XCTAssertTrue(AcademicStore(file: directory.appending(path: "data.json")).data.exams.isEmpty)
    }
    @MainActor func testGraduateGradeAliasesAndUnpublishedScores() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = AcademicStore(file: file)
        let tables = [[["开课学年","开课学期","课程编号","课程名称","学分","成绩","任课教师"],
                       ["2026-2027","1","CS101","机器学习","3","","教师"]]]
        XCTAssertEqual(try store.importTables(tables,kind: .grades,allowVerifiedEmpty: true),1)
        XCTAssertEqual(store.data.grades[0].term,"2026-2027 1")
        XCTAssertEqual(store.data.grades[0].score,"未发布")
        XCTAssertEqual(store.data.grades[0].courseCode,"CS101")
    }
    func testExistingBackupWithoutDetailMetadataStillDecodes() throws {
        let grade = try JSONDecoder().decode(Grade.self,from: Data(#"{"id":"B6619780-9907-4F13-909A-A74706571A01","name":"数学","term":"1","score":"90","credits":"3","point":"4","category":"必修"}"#.utf8))
        XCTAssertNil(grade.components)
        XCTAssertEqual(grade.name,"数学")
    }
    @MainActor func testOnlyAuthenticationURLsArePresentedAsWebContent() {
        XCTAssertTrue(AcademicSync.isAuthenticationURL(URL(string: "https://ids.chd.edu.cn/authserver/login")))
        XCTAssertTrue(AcademicSync.isAuthenticationURL(URL(string: "https://identity.chd.edu.cn/auth/realms/chd")))
        XCTAssertFalse(AcademicSync.isAuthenticationURL(URL(string: "https://portal.chd.edu.cn/login")))
        XCTAssertFalse(AcademicSync.isAuthenticationURL(URL(string: "http://bkjw.chd.edu.cn/eams/stdExamTable.action")))
    }
    @MainActor func testEAMSFinalScoreUsesLeafHeaderAndCombinedTerm() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString + ".json")
        defer { try? FileManager.default.removeItem(at: file) }
        let store = AcademicStore(file: file)
        let tables = [[["学年学期","课程名称","成绩","成绩"],
                       ["学年学期","课程名称","平时成绩","最终"],
                       ["2026-2027 1","数据结构","85","92"]]]
        XCTAssertEqual(try store.importTables(tables,kind: .grades),1)
        XCTAssertEqual(store.data.grades[0].score,"92")
        XCTAssertEqual(store.data.grades[0].term,"2026-2027 1")
    }
    @MainActor func testHeaderNormalizationMatchesReadinessAndImport() throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = AcademicStore(file: file)
        let tables = [[[" 课程名 ", "最终\n成绩", "学 分"], [" 数据结构 ", " 93 ", "3"]]]
        XCTAssertTrue(AcademicSync.hasTable(tables, kind: .grades))
        XCTAssertTrue(AcademicSync.hasRecords(tables))
        XCTAssertEqual(try store.importTables(tables, kind: .grades), 1)
        XCTAssertEqual(store.data.grades[0].name, "数据结构")
        XCTAssertEqual(store.data.grades[0].score, "93")
        XCTAssertEqual(store.data.grades[0].credits, "3")
    }
    @MainActor func testPlaceholderRowsCannotBecomeGradesOrExams() throws {
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let store = AcademicStore(file: file)
        let exams = [[["课程名", "考试日期"], ["暂无考试安排", ""]]]
        XCTAssertTrue(AcademicSync.hasTable(exams, kind: .exams))
        XCTAssertFalse(AcademicSync.hasRecords(exams))
        XCTAssertFalse(AcademicSync.hasRecords([[["课程名称", "成绩"], ["数学", "90"]]], kind: .exams))
        XCTAssertThrowsError(try store.importTables(exams, kind: .exams))
        XCTAssertEqual(try store.importTables(exams, kind: .exams, allowVerifiedEmpty: true), 0)
        XCTAssertThrowsError(try store.importTables(exams, kind: .schedule))
    }
    func testExamDateRejectsCalendarNormalization() {
        XCTAssertNil(AcademicClock.parseExam("2026-02-30 09:00"))
        XCTAssertNil(AcademicClock.parseExam("2026-12-05 24:00"))
        XCTAssertNil(AcademicClock.parseExam("2026-12-05 09:61"))
        XCTAssertNotNil(AcademicClock.parseExam("2028-02-29 09:00"))
    }
    @MainActor func testCancelAndResetDiscardSyncPresentationState() {
        let sync = AcademicSync()
        sync.cancel()
        XCTAssertFalse(sync.busy)
        XCTAssertFalse(sync.needsLogin)
        XCTAssertNil(sync.browser)
        XCTAssertNil(sync.activeServiceID)
        XCTAssertNil(sync.error)
        sync.reset()
        XCTAssertTrue(sync.semesters.isEmpty)
        XCTAssertNil(sync.resultServiceID)
    }
    func testReservedWeekBitAndRanges() {
        XCTAssertEqual(ScheduleParser.parseWeeks("01101"),[1,2,4])
        XCTAssertEqual(ScheduleParser.parseWeeks("1-3,5,7-8"),[1,2,3,5,7,8])
        XCTAssertEqual(ScheduleParser.parseWeeks(""),[])
    }
    func testScheduleMergesOnlyAdjacentPeriods() throws {
        var cells = Array(repeating: [[String: String]](),count: 77)
        let activity = ["courseName":"数学","teacherName":"教师","roomName":"WH1101","vaildWeeks":"0111","lessonNo":"M101"]
        for period in [1,2,5] { cells[period-1] = [activity,activity] }
        cells[11] = [activity]
        let bytes = try JSONSerialization.data(withJSONObject: ["unitCount":11,"activities":cells])
        let parsed = try ScheduleParser.parse(bytes)
        XCTAssertEqual(parsed.count,3)
        XCTAssertEqual(parsed.map(\.weekday),[1,1,2])
        XCTAssertEqual(parsed.map(\.startPeriod),[1,5,1])
        XCTAssertEqual(parsed.map(\.endPeriod),[2,5,1])
        XCTAssertEqual(parsed[0].weeks,[1,2,3])
    }
    func testRejectsMissingWeeksAndUnsupportedPeriods() throws {
        let data = #"{"unitCount":11,"activities":[[{"courseName":"数学","vaildWeeks":""}]]}"#.data(using: .utf8)!
        XCTAssertThrowsError(try ScheduleParser.parse(data))
        XCTAssertThrowsError(try ScheduleParser.parse(Data("{}".utf8)))
    }
    func testAcademicWeekAndBellSchedule() {
        let monday = AcademicClock.calendar.date(from: .init(year: 2026,month: 9,day: 7))!
        XCTAssertEqual(AcademicClock.week(monday,start: monday),1)
        XCTAssertEqual(AcademicClock.week(AcademicClock.day(monday,adding: 6),start: monday),1)
        XCTAssertEqual(AcademicClock.week(AcademicClock.day(monday,adding: 7),start: monday),2)
        XCTAssertEqual(AcademicClock.week(AcademicClock.day(monday,adding: -1),start: monday),0)
        XCTAssertEqual(AcademicClock.weekday(monday),1)
        XCTAssertEqual(AcademicClock.period(1).start,510)
        XCTAssertEqual(AcademicClock.period(1,south: true).start,480)
    }
    func testICSUsesUTCAndEscapesFields() {
        let monday = AcademicClock.calendar.date(from: .init(year: 2026,month: 9,day: 7))!
        let course = Course(name: "数学,基础;\n第二行",weekday: 1,startPeriod: 1,endPeriod: 2,weeks: [1])
        let text = CalendarExporter.content(AcademicData(courses: [course],semesterStart: monday))
        XCTAssertTrue(text.contains("DTSTART:20260907T003000Z"))
        XCTAssertTrue(text.contains("DTEND:20260907T020500Z"))
        XCTAssertTrue(text.contains("SUMMARY:数学\\,基础\\;\\n第二行"))
        XCTAssertFalse(text.contains("BEGIN:VEVENT\n"))
        let folded = CalendarExporter.fold(String(repeating: "中文🙂",count: 80))
        XCTAssertTrue(folded.components(separatedBy: "\r\n").allSatisfy { $0.utf8.count <= 75 })
        XCTAssertEqual(folded.replacingOccurrences(of: "\r\n ",with: ""),String(repeating: "中文🙂",count: 80))
    }
    func testExamDateParsing() {
        XCTAssertNotNil(AcademicClock.parseExam("2026-12-05 09:00-11:00"))
        XCTAssertNil(AcademicClock.parseExam("未安排"))
    }
    @MainActor func testInvalidImportDoesNotOverwriteExistingData() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = AcademicStore(file: folder.appending(path: "data.json"))
        let course = Course(name: "测试",weekday: 1,startPeriod: 1,endPeriod: 2,weeks: [1])
        try store.saveCourse(course)
        XCTAssertThrowsError(try store.importCourses([]))
        XCTAssertEqual(store.data.courses,[course])
        let restored = AcademicStore(file: folder.appending(path: "data.json"))
        XCTAssertEqual(restored.data.courses,[course])
        store.toggleDemo(true)
        store.toggleDemo(false)
        XCTAssertEqual(store.data.courses,[course])
    }
    @MainActor func testGradeAndExamTables() throws {
        let store = AcademicStore(file: URL.temporaryDirectory.appending(path: UUID().uuidString))
        let count = try store.importTables([[["学年度","学期","课程名称","学分","最终","绩点"],["2026","1","数学","5","92","4.2"]]],kind: .grades)
        XCTAssertEqual(count,1)
        XCTAssertEqual(store.data.grades.first?.score,"92")
        XCTAssertThrowsError(try store.importTables([],kind: .grades))
        XCTAssertEqual(store.data.grades.count,1)
    }
    func testAcademicScriptResourcesAreBundled() {
        let scripts = ["AcademicPageState","AcademicTables","EAMSGuard","EAMSOpen","EAMSQuery","EAMSReady","EAMSSemesters","EAMSSnapshot","EAMSTableReady"]
        for name in scripts {
            XCTAssertNotNil(Bundle.main.url(forResource: name, withExtension: "js"), "缺少打包资源 \(name).js —— 请将其加入 Xcode 工程（Copy Bundle Resources）")
        }
        XCTAssertNotNil(Bundle.main.url(forResource: "Campuses", withExtension: "json"), "缺少打包资源 Campuses.json")
    }
    func testChargingPileCatalogParsesBundledSnapshot() throws {
        guard let url = Bundle.main.url(forResource: "ChargingPileCatalog", withExtension: "json"),
              let data = try? Data(contentsOf: url) else {
            return XCTFail("缺少打包资源 ChargingPileCatalog.json")
        }
        let catalog = try ChargingPileCatalog.parse(data)
        XCTAssertGreaterThan(catalog.devices.count, 100)
        XCTAssertGreaterThan(catalog.areas.count, 5)
        XCTAssertFalse(catalog.areas.contains { $0.campusId.isEmpty })
    }
    func testChargingPileSnapshotDecodePorts() {
        let slots = ChargingPileSnapshot.decodePorts("0101", portCount: 4)
        XCTAssertEqual(slots?.map(\.status), [0, 1, 0, 1])
        let padded = ChargingPileSnapshot.decodePorts("01", portCount: 4)
        XCTAssertEqual(padded?.map(\.status), [0, 1, 2, 2])
        XCTAssertNil(ChargingPileSnapshot.decodePorts("", portCount: 4))
    }
    func testChargingPileQueryParse() throws {
        let json = #"{"ok":true,"results":{"A":{"ports":[{"num":1,"state":0},{"num":2,"state":1},{"num":3,"state":-1}]},"B":{"error":"boom"},"C":{"auth":"x"}}}"#
        let parsed = try ChargingPileQueryResult.parse(Data(json.utf8))
        let a = try XCTUnwrap(parsed["A"])
        guard case .slots(let slots) = a else { return XCTFail("A 应为 slots") }
        XCTAssertEqual(slots.map(\.status), [0, 1, 2])
        guard case .failure = parsed["B"] else { return XCTFail("B 应为 failure") }
        guard case .failure = parsed["C"] else { return XCTFail("C 应为 failure") }
    }
    func testGeoTransformStaysWithinExpectedOffset() {
        let wgs = GeoTransform.wgs84(fromGCJ02Lng: 108.91011, lat: 34.374531)
        XCTAssertLessThan(abs(wgs.latitude - 34.374531), 0.01)
        XCTAssertLessThan(abs(wgs.longitude - 108.91011), 0.01)
        XCTAssertGreaterThan(abs(wgs.latitude - 34.374531), 0.0001)
    }
}
