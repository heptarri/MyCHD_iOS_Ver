import SwiftUI
import UniformTypeIdentifiers

struct ScheduleView: View {
    @Environment(AcademicStore.self) private var store
    @Environment(\.dynamicTypeSize) private var dynamicType
    @State private var week = 1
    @State private var day = AcademicClock.weekday(Date())
    @State private var display = 0
    @State private var editing = false
    @State private var selected: Course?
    @State private var browser = false
    @State private var importer = false
    @State private var pendingURL: URL?
    @State private var confirmFile = false
    @State private var message: Message?
    private var monday: Date { AcademicClock.day(store.data.semesterStart,adding: (week-1)*7) }
    private var date: Date { AcademicClock.day(monday,adding: day-1) }
    var body: some View {
        VStack(spacing: 0) {
            weekHeader
            Picker("课表显示",selection: $display) { Text("日程").tag(0); Text("周历").tag(1) }
                .pickerStyle(.segmented).padding(.horizontal).padding(.bottom,12)
            if display == 0 || dynamicType.isAccessibilitySize { agenda } else { weekGrid }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .navigationTitle("我的课表")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("本周") { week = min(max(AcademicClock.week(Date(),start: store.data.semesterStart),1),53); day = AcademicClock.weekday(Date()) }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("添加课程",systemImage: "plus") { editing = true }
                    Button("同步学校课表",systemImage: "arrow.clockwise") { browser = true }
                    Button("导入 JSON 文件",systemImage: "doc.badge.plus") { importer = true }
                    Button("导出日历文件",systemImage: "calendar.badge.plus") {
                        do { let url = try CalendarExporter.write(store.data); message = Message(title: "已生成日历",text: "请前往“我的 → 数据与导出”分享 \(url.lastPathComponent)，可在 macOS 日历中导入。") }
                        catch { message = Message(title: "导出失败",text: error.localizedDescription) }
                    }
                } label: { Image(systemName: "plus") }
                .accessibilityLabel("课表操作")
            }
        }
        .onAppear { week = min(max(AcademicClock.week(Date(),start: store.data.semesterStart),1),53) }
        .sheet(isPresented: $editing) { CourseEditorView() }
        .sheet(item: $selected) { CourseDetailView(course: $0) }
        .sheet(isPresented: $browser) { BrowserScreen(service: .named("schedule")) }
        .fileImporter(isPresented: $importer,allowedContentTypes: [.json]) { result in
            switch result {
            case .success(let url): pendingURL = url; confirmFile = true
            case .failure(let error): message = Message(title: "无法选择文件",text: error.localizedDescription)
            }
        }
        .confirmationDialog("导入文件并替换本机对应数据？",isPresented: $confirmFile,titleVisibility: .visible) {
            Button("确认导入") {
                guard let url = pendingURL else { return }
                do { try store.importFile(url); message = Message(title: "导入成功",text: "请核对开学日期和课程周次。") }
                catch { message = Message(title: "导入失败",text: error.localizedDescription) }
                pendingURL = nil
            }
            Button("取消",role: .cancel) { pendingURL = nil }
        }
        .alert(Text(message?.title ?? ""), isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) { Button("好") { message = nil } } message: { Text(message?.text ?? "") }
    }
    private var weekHeader: some View {
        VStack(spacing: 14) {
            HStack {
                Button("上一周",systemImage: "chevron.left") { week -= 1 }.labelStyle(.iconOnly).disabled(week <= 1).frame(minWidth: 44,minHeight: 44)
                Spacer()
                Text("第 \(week) 周").font(.headline)
                Spacer()
                Button("下一周",systemImage: "chevron.right") { week += 1 }.labelStyle(.iconOnly).disabled(week >= 53).frame(minWidth: 44,minHeight: 44)
            }
            Text(monday,format: .dateTime.year().month().day())
                .font(.caption).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            if dynamicType.isAccessibilitySize {
                ScrollView(.horizontal) { dayStrip }.scrollIndicators(.hidden)
            } else { dayStrip }
        }.padding(.horizontal).padding(.bottom,16)
    }
    private var dayStrip: some View {
              HStack(spacing: 0) {
                ForEach(1...7,id: \.self) { index in
                    let value = AcademicClock.day(monday,adding: index-1)
                    Button { day = index } label: {
                        VStack(spacing: 6) {
                            Text(["一","二","三","四","五","六","日"][index-1]).font(.caption)
                            Text("\(AcademicClock.calendar.component(.day, from: value))").font(.body.weight(.semibold))
                        }
                        .fixedSize(horizontal: dynamicType.isAccessibilitySize, vertical: true)
                        .padding(.horizontal, dynamicType.isAccessibilitySize ? 12 : 0)
                        .frame(minWidth: 44, minHeight: 62)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(day == index ? Color.white : Color.primary)
                        .background(day == index ? Color.blue : .clear,in: .rect(cornerRadius: 18))
                    }.buttonStyle(.plain).accessibilityLabel(value.formatted(date: .complete,time: .omitted)).accessibilityAddTraits(day == index ? .isSelected : [])
                }
              }
    }
    private var agenda: some View {
        List {
            if store.isDemo { Label("演示课表",systemImage: "play.rectangle").foregroundStyle(.orange) }
            if store.data.courses.isEmpty {
                ContentUnavailableView {
                    Label("还没有课表",systemImage: "calendar.badge.plus")
                } description: { Text("从教务网页提取课程，或手动记录你的学习计划。") } actions: {
                    Button("导入课表") { browser = true }.buttonStyle(.borderedProminent)
                    Button("手动添加") { editing = true }
                }
            } else {
                let lessons = store.occurrences(on: date)
                Section {
                    if lessons.isEmpty { ContentUnavailableView("这天没有课",systemImage: "cup.and.saucer",description: Text("可切换日期，或检查课程周次与开学日期。")) }
                    ForEach(lessons) { lesson in
                        Button { selected = lesson.course } label: { CourseRow(course: lesson.course,time: "\(AcademicClock.timeText(AcademicClock.period(lesson.course.startPeriod,south: store.data.southCampus).start))–\(AcademicClock.timeText(AcademicClock.period(lesson.course.endPeriod,south: store.data.southCampus).end))") }.buttonStyle(.plain)
                    }
                } header: { Text(date,format: .dateTime.month().day().weekday(.wide)) }
            }
        }.listStyle(.insetGrouped)
    }
    private var weekGrid: some View {
        ScrollView([.vertical,.horizontal]) {
            Grid(alignment: .topLeading,horizontalSpacing: 5,verticalSpacing: 5) {
                GridRow {
                    Text("节次").font(.caption).frame(width: 38)
                    ForEach(1...7,id: \.self) { index in Text("周"+["一","二","三","四","五","六","日"][index-1]).font(.caption.weight(.medium)).frame(width: 84) }
                }
                ForEach(1...11,id: \.self) { period in
                    GridRow {
                        VStack(spacing: 4) {
                            Text("\(period)").font(.subheadline.weight(.semibold))
                            Text(AcademicClock.timeText(AcademicClock.period(period,south: store.data.southCampus).start)).font(.caption2).foregroundStyle(.secondary)
                        }.frame(width: 38).frame(minHeight: 86)
                        ForEach(1...7,id: \.self) { weekday in
                            let courses = store.data.courses.filter { $0.weekday == weekday && $0.weeks.contains(week) && ($0.startPeriod...$0.endPeriod).contains(period) }
                            VStack(alignment: .leading,spacing: 4) {
                                ForEach(courses) { course in
                                    Button { selected = course } label: {
                                        VStack(alignment: .leading,spacing: 4) {
                                            Text(course.name).font(.caption.weight(.semibold)).lineLimit(3)
                                            if period == course.startPeriod { Text(course.room).font(.caption2).lineLimit(2) }
                                        }.frame(maxWidth: .infinity,alignment: .leading).padding(7)
                                            .foregroundStyle(courseColor(course.colorIndex))
                                            .background(courseColor(course.colorIndex).opacity(0.12),in: .rect(cornerRadius: 10))
                                    }.buttonStyle(.plain)
                                }
                                if courses.isEmpty { Color.clear.frame(height: 76) }
                            }.frame(width: 84,alignment: .topLeading).frame(minHeight: 86,alignment: .topLeading)
                        }
                    }
                }
            }.padding()
        }
    }
}

struct CourseEditorView: View {
    @Environment(AcademicStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var course: Course
    @State private var startWeek: Int
    @State private var endWeek: Int
    @State private var parity = 0
    @State private var error: String?
    @State private var replaceWeekPattern = false
    private let originalWeeks: [Int]?
    init(course: Course? = nil) {
        let value = course ?? Course(name: "",weekday: AcademicClock.weekday(Date()),startPeriod: 1,endPeriod: 2,weeks: Array(1...16))
        _course = State(initialValue: value)
        _startWeek = State(initialValue: value.weeks.min() ?? 1)
        _endWeek = State(initialValue: value.weeks.max() ?? 16)
        originalWeeks = course?.weeks
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("课程信息") {
                    TextField("课程名称",text: $course.name)
                    TextField("教室或地点",text: $course.room)
                    TextField("任课教师",text: $course.teacher)
                    TextField("课程代码（可选）",text: $course.code)
                }
                Section("上课时间") {
                    Picker("星期",selection: $course.weekday) { ForEach(1...7,id: \.self) { Text("星期"+["一","二","三","四","五","六","日"][$0-1]).tag($0) } }
                    Stepper("开始：第 \(course.startPeriod) 节",value: $course.startPeriod,in: 1...11)
                        .onChange(of: course.startPeriod) { _,value in if course.endPeriod < value { course.endPeriod = value } }
                    Stepper("结束：第 \(course.endPeriod) 节",value: $course.endPeriod,in: course.startPeriod...11)
                }
                Section {
                    if originalWeeks != nil {
                        Text("原周次：\(course.weekText)").font(.caption).foregroundStyle(.secondary)
                        Toggle("重新设置周次",isOn: $replaceWeekPattern)
                    }
                    if originalWeeks == nil || replaceWeekPattern {
                        Stepper("从第 \(startWeek) 周",value: $startWeek,in: 1...53).onChange(of: startWeek) { _,value in if endWeek < value { endWeek = value } }
                        Stepper("到第 \(endWeek) 周",value: $endWeek,in: startWeek...53)
                        Picker("上课周",selection: $parity) { Text("每周").tag(0); Text("单周").tag(1); Text("双周").tag(2) }
                    }
                    Picker("课程颜色",selection: $course.colorIndex) {
                        ForEach(0..<6,id: \.self) { index in Text(["蓝色","青色","靛蓝","橙色","粉色","紫色"][index]).tag(index) }
                    }
                } header: { Text("周次与外观") } footer: { Text("周次从设置中的“第一周周一”开始计算。") }
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle(originalWeeks == nil ? "添加课程" : "编辑课程").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        var value = course
                        value.name = value.name.trimmingCharacters(in: .whitespacesAndNewlines)
                        if originalWeeks == nil || replaceWeekPattern { value.weeks = Array(startWeek...endWeek).filter { parity == 0 || (parity == 1 ? $0%2 == 1 : $0%2 == 0) } }
                        do { try store.saveCourse(value); dismiss() } catch { self.error = error.localizedDescription }
                    }.disabled(course.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

struct CourseDetailView: View {
    @Environment(AcademicStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let course: Course
    @State private var editing = false
    @State private var confirmDelete = false
    @State private var map = false
    @State private var error: String?
    private var current: Course { store.data.courses.first { $0.id == course.id } ?? course }
    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Image(systemName: "book.closed.fill").font(.largeTitle).foregroundStyle(courseColor(current.colorIndex)).padding(.vertical,8)
                    Text(current.name).font(.title2.bold())
                    if !current.code.isEmpty { Text(current.code).font(.caption).foregroundStyle(.secondary) }
                }
                Section("课程安排") {
                    LabeledContent("星期",value: "星期"+["一","二","三","四","五","六","日"][current.weekday-1])
                    LabeledContent("节次",value: current.periodText)
                    LabeledContent("周次",value: current.weekText)
                    LabeledContent("教师",value: current.teacher.isEmpty ? "未提供" : current.teacher)
                    LabeledContent("地点",value: current.room.isEmpty ? "未提供" : current.room)
                    if !current.room.isEmpty { Button("在校园地图中搜索",systemImage: "map") { map = true } }
                }
                Section { Button("删除课程",role: .destructive) { confirmDelete = true } }
            }
            .navigationTitle("课程详情").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("完成") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("编辑") { editing = true } }
            }
            .sheet(isPresented: $editing) { CourseEditorView(course: current) }
            .sheet(isPresented: $map) { NavigationStack { CampusMapView(initialQuery: current.room) } }
            .confirmationDialog("删除这门课程？",isPresented: $confirmDelete,titleVisibility: .visible) {
                Button("删除",role: .destructive) { do { try store.deleteCourse(current.id); dismiss() } catch { self.error = error.localizedDescription } }
            }
            .alert("删除失败",isPresented: Binding(get: { error != nil },set: { if !$0 { error = nil } })) { Button("好") { error = nil } } message: { Text(error ?? "") }
        }
    }
}
