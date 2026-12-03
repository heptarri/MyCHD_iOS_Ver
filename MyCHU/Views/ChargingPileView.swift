import SwiftUI
import MapKit

private struct CampusFilter: Identifiable {
    let id: String
    let label: String
}

/// 空闲充电桩的原生页面外壳（作为服务入口的 sheet 呈现）。
struct ChargingPileScreen: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ChargingPileView()
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }
}

struct ChargingPileView: View {
    @State private var store = ChargingPileStore.shared
    @State private var search = ""
    @State private var onlyFree = false
    @State private var sort = Sort.number
    @State private var campusID: String?
    @State private var areaID: String?
    @State private var selected: ChargingPileDevice?

    enum Sort: String, CaseIterable, Identifiable {
        case number = "按编号", available = "空闲优先"
        var id: String { rawValue }
    }

    private var areas: [ChargingPileArea] { store.catalog?.areas ?? [] }

    private var campuses: [CampusFilter] {
        var seen = Set<String>()
        var list: [CampusFilter] = []
        for area in areas where seen.insert(area.campusId).inserted {
            list.append(CampusFilter(id: area.campusId, label: area.campusLabel))
        }
        return list.sorted { $0.id < $1.id }
    }

    /// 校区/分区过滤后的设备（不含搜索、排序与「只看空闲」）。
    private var scopedDevices: [ChargingPileDevice] {
        guard let catalog = store.catalog else { return [] }
        var list = catalog.devices
        if let campusID { list = list.filter { $0.area.campusId == campusID } }
        if let areaID { list = list.filter { $0.area.id == areaID } }
        return list
    }

    private var filteredDevices: [ChargingPileDevice] {
        var list = scopedDevices
        if !search.isEmpty {
            list = list.filter { "\($0.code) \($0.name) \($0.id)".localizedCaseInsensitiveContains(search) }
        }
        if onlyFree { list = list.filter { store.availability(for: $0) == .free } }
        switch sort {
        case .number:
            list.sort { $0.code.localizedStandardCompare($1.code) == .orderedAscending }
        case .available:
            list.sort { freeRank($0) > freeRank($1) }
        }
        return list
    }

    var body: some View {
        Group {
            if store.catalog == nil { ProgressView("正在加载充电桩…").frame(maxWidth: .infinity, maxHeight: .infinity) }
            else { content }
        }
        .navigationTitle("空闲充电桩")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await store.ensureCatalog()
            await store.refreshSnapshot()
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "桩号或设备编号")
        .sheet(item: $selected) { ChargingPileDeviceDetail(device: $0) }
    }

    private var content: some View {
        List {
            Section { summary; filters }
            if store.isRefreshing {
                Section {
                    ProgressView(value: Double(store.completed), total: Double(max(store.total, 1))) {
                        Text("查询中 \(store.completed)/\(store.total)")
                    }
                }
            }
            if let banner = store.banner {
                Section {
                    Label(banner, systemImage: "exclamationmark.triangle").font(.footnote).foregroundStyle(.secondary)
                    Button("重试") { Task { await store.refreshAll(force: true) } }.disabled(store.isRefreshing)
                }
            }
            if filteredDevices.isEmpty {
                Section {
                    ContentUnavailableView {
                        Label(onlyFree ? "暂无已确认空闲的设备" : "没有匹配的设备", systemImage: "ev.charger")
                    } description: { Text("可清除筛选或更换分区。") } actions: {
                        Button("清除筛选") { search = ""; onlyFree = false; campusID = nil; areaID = nil }
                    }
                }
            } else {
                let grouped = Dictionary(grouping: filteredDevices, by: { $0.area.id })
                ForEach(grouped.keys.sorted(), id: \.self) { key in
                    Section(areaLabel(key)) {
                        ForEach(grouped[key] ?? []) { device in deviceRow(device) }
                    }
                }
            }
            Section {
                Text("数据来自第三方充电平台，请以现场为准。").font(.footnote).foregroundStyle(.secondary)
                if let v = store.catalog?.siteVersion, !v.isEmpty {
                    Text("站点目录 \(v)").font(.caption2).foregroundStyle(.tertiary)
                }
            }
        }
        .refreshable { await store.refreshAll(force: true) }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task { await store.refreshAll(force: true) }
                } label: { Image(systemName: "arrow.clockwise") }
                .disabled(store.isRefreshing).accessibilityLabel("刷新")
            }
        }
    }

    private var summary: some View {
        let withStatus = scopedDevices.filter { store.status(for: $0) != nil }
        let freeSlots = withStatus.reduce(0) { $0 + (store.status(for: $1)?.freeSlots ?? 0) }
        let knownSlots = withStatus.reduce(0) { $0 + (store.status(for: $1)?.slots.count ?? 0) }
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(withStatus.isEmpty ? "空闲插座 —" : "空闲插座 \(freeSlots)/\(knownSlots)")
                    .font(.headline).foregroundStyle(.green)
                Spacer()
                Text(scopedDevices.isEmpty ? "" : (withStatus.count == scopedDevices.count ? "\(scopedDevices.count) 台" : "已更新 \(withStatus.count)/\(scopedDevices.count) 台"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let updatedAt = store.updatedAt {
                Label("更新于 \(updatedAt.formatted(date: .omitted, time: .standard))", systemImage: "clock")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Menu {
                    Button("全部校区") { campusID = nil; areaID = nil }
                    ForEach(campuses) { campus in
                        Button(campus.label) { campusID = campus.id; areaID = nil }
                    }
                } label: {
                    Label(campusID.map(campusLabel) ?? "全部校区", systemImage: "building.2")
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.bordered)

                Menu {
                    Button("全部分区") { areaID = nil }
                    ForEach(areas.filter { campusID == nil || $0.campusId == campusID }) { area in
                        Button(area.label) { areaID = area.id }
                    }
                } label: {
                    Label(areaID.map(areaLabel) ?? "全部分区", systemImage: "mappin.and.ellipse")
                        .frame(maxWidth: .infinity)
                }.buttonStyle(.bordered)
            }
            HStack {
                Picker("排序", selection: $sort) {
                    ForEach(Sort.allCases) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.menu).labelsHidden()
                Spacer()
                Toggle("只看空闲", isOn: $onlyFree).toggleStyle(.switch).controlSize(.mini)
            }
        }
    }

    private func deviceRow(_ device: ChargingPileDevice) -> some View {
        Button { selected = device } label: {
            HStack(spacing: 12) {
                Circle().fill(availabilityColor(device)).frame(width: 10, height: 10).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(device.code).font(.headline)
                    Text(device.name).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                Text(statusText(device)).font(.subheadline).foregroundStyle(store.availability(for: device) == .free ? .green : .secondary)
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("pile-\(device.id)")
    }

    private func availabilityColor(_ device: ChargingPileDevice) -> Color {
        switch store.availability(for: device) {
        case .free: return .green
        case .occupied: return .gray
        case .unknown: return .orange
        }
    }

    private func statusText(_ device: ChargingPileDevice) -> String {
        if let status = store.status(for: device) {
            return status.freeSlots > 0 ? "\(status.freeSlots)/\(status.slots.count) 空闲" : "无空闲"
        }
        if store.failure(for: device) != nil { return "状态未知" }
        return "待查询"
    }

    private func freeRank(_ device: ChargingPileDevice) -> Int {
        switch store.availability(for: device) {
        case .unknown: return -1
        case .occupied: return 0
        case .free: return store.status(for: device)?.freeSlots ?? 1
        }
    }

    private func campusLabel(_ id: String) -> String { campuses.first(where: { $0.id == id })?.label ?? id }
    private func areaLabel(_ id: String) -> String { areas.first(where: { $0.id == id })?.label ?? id }
}

struct ChargingPileDeviceDetail: View {
    @State private var store = ChargingPileStore.shared
    @Environment(\.dismiss) private var dismiss
    let device: ChargingPileDevice

    private var subtitle: String {
        [device.area.campusLabel, device.area.label, device.name].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text(device.code).font(.title2.bold())
                    Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                }
                Section("插座状态") {
                    if let status = store.status(for: device) {
                        LabeledContent("空闲", value: "\(status.freeSlots)")
                        LabeledContent("占用", value: "\(status.occupiedSlots)")
                        LabeledContent("其他", value: "\(status.otherSlots)")
                        portsGrid(status.slots)
                        Text("更新于 \(status.fetchedAt.formatted(date: .omitted, time: .standard))")
                            .font(.caption).foregroundStyle(.secondary)
                    } else if let failure = store.failure(for: device) {
                        Text(failure).foregroundStyle(.secondary)
                    } else {
                        Text("尚未查询，下拉列表刷新。").foregroundStyle(.secondary)
                    }
                }
                if let coordinate = device.coordinate {
                    Section("位置") {
                        Map(initialPosition: .region(MKCoordinateRegion(center: coordinate, latitudinalMeters: 350, longitudinalMeters: 350))) {
                            Marker(device.code, coordinate: coordinate)
                        }
                        .frame(height: 200).clipShape(RoundedRectangle(cornerRadius: 12))
                        Button("在 Apple 地图中打开", systemImage: "arrow.triangle.turn.up.right.diamond") {
                            let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
                            item.name = "\(device.code) 号桩"
                            item.openInMaps()
                        }
                    }
                }
            }
            .navigationTitle("\(device.code) 号桩").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("完成") { dismiss() } } }
        }
    }

    private func portsGrid(_ slots: [ChargingPileSlot]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 4), spacing: 6) {
            ForEach(slots) { slot in
                VStack(spacing: 2) {
                    Text("\(slot.slotId)").font(.subheadline.weight(.semibold))
                    Text(slot.isFree ? "空闲" : slot.isOccupied ? "占用" : "其他").font(.caption2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity).padding(.vertical, 8)
                .background(slot.isFree ? Color.green.opacity(0.16) : slot.isOccupied ? Color.gray.opacity(0.16) : Color.orange.opacity(0.16), in: .rect(cornerRadius: 8))
            }
        }
    }
}
