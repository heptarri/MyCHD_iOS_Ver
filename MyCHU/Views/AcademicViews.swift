import SwiftUI

struct GradesView: View {
    @Environment(AcademicStore.self) private var store
    @State private var search = ""
    @Environment(\.dynamicTypeSize) private var dynamicType
    let service: CampusService
    init(service: CampusService = .named("grades")) { self.service = service }
    private var grades: [Grade] { store.data.grades.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.term.localizedCaseInsensitiveContains(search) } }
    private var terms: [String] { Array(Set(grades.map(\.term))).sorted(by: >) }
    private var weightedAverage: Double? {
        let numeric = store.data.grades.compactMap { grade -> (Double,Double)? in
            guard let score = Double(grade.score),let credit = Double(grade.credits), credit > 0, (0...100).contains(score) else { return nil }
            return (score,credit)
        }
        let credits = numeric.reduce(0) { $0+$1.1 }
        return credits > 0 ? numeric.reduce(0) { $0+$1.0*$1.1 }/credits : nil
    }
    var body: some View {
        List {
            AcademicSyncControls(service: service)
            if store.isDemo { Label("演示成绩",systemImage: "play.rectangle").foregroundStyle(.orange) }
            if store.data.grades.isEmpty {
                ContentUnavailableView("还没有成绩数据",systemImage: "chart.bar.xaxis",description: Text("登录学校账号后，App 会自动查询成绩。下拉可刷新；查询失败时仍可查看缓存。"))

            } else {
                Section {
                    let layout = dynamicType.isAccessibilitySize
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 20))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 20))
                    layout {
                        VStack(alignment: .leading,spacing: 8) { Text("课程总数").font(.subheadline).foregroundStyle(.secondary); Text("\(store.data.grades.count)").font(.largeTitle.bold()).monospacedDigit() }
                        if !dynamicType.isAccessibilitySize { Spacer() }
                        if let average = weightedAverage {
                            VStack(alignment: dynamicType.isAccessibilitySize ? .leading : .trailing,spacing: 8) { Text("学分加权均分").font(.subheadline).foregroundStyle(.secondary); Text(average,format: .number.precision(.fractionLength(1))).font(.largeTitle.bold()).foregroundStyle(.blue).monospacedDigit() }
                        }
                    }.padding(.vertical,12)
                } footer: { Text("均分仅统计已导入且成绩、学分均为数字的课程；不是学校认定的 GPA。") }
                ForEach(terms,id: \.self) { term in
                    Section(term.isEmpty ? "课程成绩" : term) {
                        ForEach(grades.filter { $0.term == term }) { grade in
                            NavigationLink { GradeDetailView(grade: grade) } label: {
                            let layout = dynamicType.isAccessibilitySize
                                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                                : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
                            layout {
                                VStack(alignment: .leading,spacing: 6) {
                                    Text(grade.name).font(.headline)
                                    Text([grade.credits.isEmpty ? "" : "\(grade.credits) 学分",grade.point.isEmpty ? "" : "绩点 \(grade.point)",grade.category].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                                }
                                if !dynamicType.isAccessibilitySize { Spacer() }
                                Text(grade.score).font(.title3.weight(.semibold)).foregroundStyle((Double(grade.score) ?? 100) < 60 ? .red : .blue)
                            }.padding(.vertical,4)
                            }
                        }
                    }
                }
            }
            if !store.data.grades.isEmpty && grades.isEmpty {
                ContentUnavailableView.search(text: search)
            }
        }
        .academicSync(service)
        .navigationTitle("我的成绩")
        .searchable(text: $search,placement: .navigationBarDrawer(displayMode: .always),prompt: "搜索课程或学期")
        .refreshable { await AcademicSync.shared.sync(service,store: store) }
    }
}

struct ExamsView: View {
    @Environment(AcademicStore.self) private var store
    let service: CampusService
    init(service: CampusService = .named("exams")) { self.service = service }
    var body: some View {
        List {
            AcademicSyncControls(service: service)
            if store.data.exams.isEmpty {
                ContentUnavailableView("暂无考试数据",systemImage: "pencil.and.list.clipboard",description: Text("此处仅显示本机数据。学校是否已发布考试，请以教务系统为准。"))

            }
            ForEach(store.data.exams.sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }) { exam in
                Section {
                    VStack(alignment: .leading,spacing: 12) {
                        Text(exam.name).font(.headline)
                        Label(exam.dateText + " " + exam.timeText,systemImage: "calendar").font(.subheadline)
                        Label(exam.room.isEmpty ? "地点待定" : exam.room,systemImage: "mappin.and.ellipse").foregroundStyle(.secondary)
                        if let type = exam.examType, !type.isEmpty { LabeledContent("考试类别",value: type) }
                        if let status = exam.status, !status.isEmpty { LabeledContent("考试情况",value: status) }
                        if let note = exam.note, !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
                        if !exam.seat.isEmpty { Text("座位：\(exam.seat)").font(.subheadline).foregroundStyle(.secondary) }
                        if let date = exam.date, date > Date() {
                            Text("距离考试 \(max(0,AcademicClock.calendar.dateComponents([.day],from: Date(),to: date).day ?? 0)) 天")
                                .font(.caption.weight(.medium)).foregroundStyle(.orange)
                        } else if exam.date == nil { Text("未能识别准确时间，不会安排提醒。").font(.caption).foregroundStyle(.secondary) }
                    }.padding(.vertical,8)
                }
            }
        }
        .academicSync(service)
        .navigationTitle("考试安排")
        .refreshable { await AcademicSync.shared.sync(service,store: store) }
    }
}

struct GradeDetailView: View {
    let grade: Grade
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading,spacing: 12) {
                    Text(grade.name).font(.title2.bold())
                    Text(grade.score).font(.system(.largeTitle,design: .rounded,weight: .bold)).foregroundStyle(.blue)
                    Text(grade.term).font(.subheadline).foregroundStyle(.secondary)
                }.padding(.vertical,12)
            }
            Section("课程信息") {
                if let code = grade.courseCode, !code.isEmpty { LabeledContent("课程代码",value: code) }
                if let teacher = grade.teacher, !teacher.isEmpty { LabeledContent("教师",value: teacher) }
                LabeledContent("学分",value: grade.credits.isEmpty ? "未提供" : grade.credits)
                LabeledContent("绩点",value: grade.point.isEmpty ? "未提供" : grade.point)
                LabeledContent("课程性质",value: grade.category.isEmpty ? "未提供" : grade.category)
            }
            if let components = grade.components, !components.isEmpty {
                Section("分项成绩") {
                    ForEach(components.keys.sorted(),id: \.self) { key in LabeledContent(key,value: components[key] ?? "") }
                }
            }
        }.navigationTitle("成绩详情").navigationBarTitleDisplayMode(.inline)
    }
}
