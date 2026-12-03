import SwiftUI

struct ServicesView: View {
    @State private var search = ""
    @FocusState private var searchFocused: Bool
    @State private var selected: CampusService?
    private var results: [CampusService] {
        CampusService.all.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) || $0.subtitle.localizedCaseInsensitiveContains(search) }
    }
    var body: some View {
        VStack(spacing: 0) {
          List {
            if search.isEmpty { Section {
                NavigationLink { GradesView() } label: { Label("我的成绩",systemImage: "chart.bar.xaxis") }
                NavigationLink { ExamsView() } label: { Label("考试安排",systemImage: "pencil.and.list.clipboard") }
            } header: { Text("学业中心") } footer: { Text("课表、成绩与考试自动同步并缓存，使用原生页面查看。尚未原生化的服务保留学校网页入口。") } }
            ForEach(CampusService.Category.allCases) { category in
                let items = results.filter { $0.category == category }
                if !items.isEmpty {
                    Section(category.rawValue) {
                        ForEach(items) { service in
                            Button {
                                searchFocused = false
                                selected = service
                            } label: {
                                HStack(spacing: 14) {
                                    ServiceIcon(service: service)
                                    VStack(alignment: .leading,spacing: 4) {
                                        Text(service.name).foregroundStyle(.primary)
                                        Text(service.nativePage != nil ? "原生查询" : (service.capture != nil ? "原生查询 · 网页可用" : (service.url == nil ? "暂未接入" : "学校网页服务"))).font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: (service.nativePage == nil && service.url == nil) ? "info.circle" : "chevron.right").font(.caption).foregroundStyle(.tertiary)
                                }.padding(.vertical,4).contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityIdentifier("service-\(service.id)")
                        }
                    }
                }
            }
        }
        .overlay {
            if !search.isEmpty && results.isEmpty { ContentUnavailableView.search(text: search).accessibilityIdentifier("service-search-empty") }
        }
        .navigationTitle("校园服务")
        .searchable(text: $search,placement: .navigationBarDrawer(displayMode: .always),prompt: "搜索课程、教务、生活服务")
        .searchFocused($searchFocused)
        }
        .sheet(item: $selected) { BrowserScreen(service: $0) }
    }
}
