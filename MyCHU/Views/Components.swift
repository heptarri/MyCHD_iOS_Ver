import SwiftUI
import UniformTypeIdentifiers

struct GlassButton: View {
    let title: String
    let symbol: String
    var prominent = true
    let action: () -> Void
    var body: some View {
        if #available(iOS 26.0, *) {
            if prominent { Button(title,systemImage: symbol,action: action).buttonStyle(.glassProminent).controlSize(.large) }
            else { Button(title,systemImage: symbol,action: action).buttonStyle(.glass).controlSize(.large) }
        } else {
            if prominent { Button(title,systemImage: symbol,action: action).buttonStyle(.borderedProminent).controlSize(.large) }
            else { Button(title,systemImage: symbol,action: action).buttonStyle(.bordered).controlSize(.large) }
        }
    }
}

let courseColors: [Color] = [.blue,.teal,.indigo,.orange,.pink,.purple]
func courseColor(_ index: Int) -> Color { courseColors[abs(index % courseColors.count)] }

struct CourseRow: View {
    let course: Course
    var time: String?
    var body: some View {
        HStack(alignment: .top,spacing: 14) {
            RoundedRectangle(cornerRadius: 3).fill(courseColor(course.colorIndex)).frame(width: 4)
            VStack(alignment: .leading,spacing: 6) {
                Text(course.name).font(.headline)
                Text([course.room,course.teacher].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.subheadline).foregroundStyle(.secondary)
                Text(time ?? course.periodText).font(.caption.weight(.medium)).foregroundStyle(courseColor(course.colorIndex))
            }
            .frame(maxWidth: .infinity,alignment: .leading)
            Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.tertiary)
        }
        .padding(.vertical,6)
        .fixedSize(horizontal: false,vertical: true)
        .contentShape(Rectangle())
    }
}

struct ServiceIcon: View {
    let service: CampusService
    var body: some View {
        Image(systemName: service.symbol)
            .font(.title3)
            .frame(width: 42,height: 42)
            .foregroundStyle(service.category == .study ? .blue : service.category == .life ? .teal : .indigo)
            .background((service.category == .study ? Color.blue : service.category == .life ? .teal : .indigo).opacity(0.1),in: .rect(cornerRadius: 12))
            .accessibilityHidden(true)
    }
}

struct JSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}

struct Message: Identifiable { let id = UUID(); let title: String; let text: String }
