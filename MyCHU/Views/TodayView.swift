import SwiftUI

struct TodayView: View {
    @Environment(AcademicStore.self) private var store
    @State private var service: CampusService?
    @State private var selectedCourse: Course?
    @State private var addCourse = false
    var body: some View {
        TimelineView(.periodic(from: .now,by: 60)) { timeline in
            let lessons = store.occurrences(on: timeline.date)
            let upcoming = lessons.first { $0.end > timeline.date }
            List {
                if store.isDemo { Section { Label("正在查看示例数据",systemImage: "play.rectangle").foregroundStyle(.orange) } }
                Section {
                    VStack(alignment: .leading,spacing: 18) {
                        HStack {
                            Label("长安大学",systemImage: "building.2").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                            Spacer()
                            Text(weekLabel(timeline.date)).font(.caption.weight(.semibold)).foregroundStyle(.blue)
                        }
                        Text(timeline.date,format: .dateTime.month().day().weekday()).font(.subheadline).foregroundStyle(.secondary)
                        Text(greeting(timeline.date)).font(.largeTitle.bold())
                        if let upcoming {
                            Text(upcoming.start > timeline.date ? "下一节课" : "正在上课").font(.subheadline).foregroundStyle(.secondary)
                            Button { selectedCourse = upcoming.course } label: {
                                CourseRow(course: upcoming.course,time: range(upcoming))
                            }.buttonStyle(.plain)
                        } else if lessons.isEmpty {
                            Text(store.data.courses.isEmpty ? "从一张课表，开始新的一天。" : "今天没有课程安排，给自己留点时间。")
                                .font(.body).foregroundStyle(.secondary)
                            if store.data.courses.isEmpty {
                                GlassButton(title: "导入教务课表",symbol: "arrow.down.doc") { service = .named("schedule") }
                            }
                        } else { Label("今天的课程已结束",systemImage: "checkmark.circle.fill").foregroundStyle(.teal) }
                    }
                    .padding(.vertical,16)
                }
                Section("常用服务") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 80))],spacing: 20) {
                        ForEach(["grades","exams","classroom","library","bus","portal"],id: \.self) { id in
                            let item = CampusService.named(id)
                            Button { service = item } label: {
                                VStack(spacing: 8) { ServiceIcon(service: item); Text(item.name).font(.caption).foregroundStyle(.primary) }
                                    .frame(maxWidth: .infinity,minHeight: 72).contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }.padding(.vertical,10)
                }
                Section {
                    if lessons.isEmpty {
                        ContentUnavailableView("今天暂无课程",systemImage: "sun.max",description: Text("导入课表或手动添加课程后，会在这里按时间排列。"))
                    } else {
                        ForEach(lessons) { lesson in
                            Button { selectedCourse = lesson.course } label: { CourseRow(course: lesson.course,time: range(lesson)) }.buttonStyle(.plain)
                        }
                    }
                } header: { HStack { Text("今日课程"); Spacer(); Text("\(lessons.count) 节安排") } }
                if let error = store.storageError { Section("本地数据") { Text(error).foregroundStyle(.red) } }
            }
            .navigationTitle("今日")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("添加课程",systemImage: "plus") { addCourse = true } }
            }
        }
        .sheet(item: $service) { BrowserScreen(service: $0) }
        .sheet(item: $selectedCourse) { CourseDetailView(course: $0) }
        .sheet(isPresented: $addCourse) { CourseEditorView() }
    }
    private func range(_ occurrence: CourseOccurrence) -> String {
        "\(AcademicClock.timeText(AcademicClock.period(occurrence.course.startPeriod,south: store.data.southCampus).start))–\(AcademicClock.timeText(AcademicClock.period(occurrence.course.endPeriod,south: store.data.southCampus).end)) · \(occurrence.course.periodText)"
    }
    private func weekLabel(_ date: Date) -> String {
        let week = AcademicClock.week(date,start: store.data.semesterStart)
        return week < 1 ? "学期尚未开始" : week > 53 ? "请检查开学日期" : "第 \(week) 周"
    }
    private func greeting(_ date: Date) -> String {
        switch AcademicClock.calendar.component(.hour,from: date) { case 0..<6: "夜深了"; case 6..<12: "上午好"; case 12..<18: "下午好"; default: "晚上好" }
    }
}
