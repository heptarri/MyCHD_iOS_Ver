import SwiftUI
import MapKit
import CoreLocation

@MainActor @Observable
final class LocationPermission: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    var denied = false
    override init() { super.init(); manager.delegate = self }
    func request() {
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        else { denied = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted }
    }
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.denied = status == .denied || status == .restricted }
    }
}

struct CampusMapView: View {
    @State private var campuses: [Campus] = []
    @State private var campusID = "weishui"
    @State private var query: String
    @State private var selected: CampusPlace?
    @State private var camera: MapCameraPosition = .region(.init(center: .init(latitude: 34.37162,longitude: 108.89754),span: .init(latitudeDelta: 0.015,longitudeDelta: 0.02)))
    @State private var location = LocationPermission()
    @State private var error: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    init(initialQuery: String = "") { _query = State(initialValue: initialQuery) }
    private var campus: Campus? { campuses.first { $0.id == campusID } }
    private var places: [CampusPlace] { (campus?.places ?? []).filter { $0.matches(query.trimmingCharacters(in: .whitespacesAndNewlines)) } }
    var body: some View {
        Map(position: $camera) {
            UserAnnotation()
            ForEach(places) { place in
                Annotation(place.name,coordinate: place.coordinate) {
                    Button {
                        selected = place
                        move(to: place.coordinate,span: 0.004)
                    } label: {
                        Image(systemName: place.category == "building" ? "building.2.fill" : "mappin")
                            .font(.callout).foregroundStyle(.white).padding(10)
                            .background(selected?.id == place.id ? .orange : .blue,in: .circle)
                            .shadow(color: .black.opacity(0.12),radius: 4,y: 2)
                    }.buttonStyle(.plain).accessibilityLabel(place.name)
                }
            }
        }
        .mapStyle(.standard(elevation: .flat,pointsOfInterest: .excludingAll))
        .mapControls { MapCompass(); MapScaleView() }
        .navigationTitle("校园地图")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query,prompt: "建筑、地点或教室编码，例如 WH1101")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Picker("校区",selection: $campusID) { ForEach(campuses) { Text($0.name).tag($0.id) } }
                } label: { Label(campus?.name ?? "选择校区",systemImage: "building.2") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("定位",systemImage: "location") {
                    location.request()
                    camera = .userLocation(fallback: .region(.init(center: campus?.coordinate ?? .init(latitude: 34.37162,longitude: 108.89754),span: .init(latitudeDelta: 0.015,longitudeDelta: 0.02))))
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                if let error { Text(error).font(.footnote).foregroundStyle(.red) }
                if !query.isEmpty && selected == nil {
                    if places.isEmpty { Text("此校区未找到相关地点，可尝试建筑名称或切换校区。").font(.footnote).padding() }
                    else {
                        ScrollView(.horizontal) {
                            HStack {
                                ForEach(places.prefix(12)) { place in
                                    Button(place.name) { selected = place; move(to: place.coordinate,span: 0.004) }.buttonStyle(.bordered).accessibilityIdentifier("place-result-\(place.id)")
                                }
                            }.padding(.horizontal)
                        }
                    }
                }
                if let selected {
                    HStack(alignment: .top,spacing: 12) {
                        Image(systemName: "mappin.circle.fill").font(.largeTitle).foregroundStyle(.blue)
                        VStack(alignment: .leading,spacing: 6) {
                            Text(selected.name).font(.headline)
                            Text(campus?.name ?? "").font(.subheadline).foregroundStyle(.secondary)
                            Button("使用 Apple 地图导航",systemImage: "arrow.triangle.turn.up.right.diamond") {
                                let item = MKMapItem(placemark: MKPlacemark(coordinate: selected.coordinate))
                                item.name = selected.name
                                item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
                            }.font(.subheadline)
                        }
                        Spacer(minLength: 0)
                        Button("关闭地点详情",systemImage: "xmark.circle.fill") { self.selected = nil }.labelStyle(.iconOnly).foregroundStyle(.secondary).frame(minWidth: 44,minHeight: 44)
                    }.padding(18).background(.regularMaterial,in: .rect(cornerRadius: 24)).padding(.horizontal)
                }
                Text("地点：MyCHU / © OpenStreetMap 贡献者 · 底图：Apple Maps")
                    .font(.caption2).foregroundStyle(.secondary).padding(.horizontal,6).padding(.vertical,4).background(.regularMaterial,in: .capsule)
            }.padding(.bottom,8)
        }
        .task {
            do {
                campuses = try Campus.load()
                if !query.isEmpty, let match = campuses.first(where: { $0.places.contains(where: { $0.matches(query) }) }) { campusID = match.id }
                if !query.isEmpty, let first = places.first { selected = first; move(to: first.coordinate,span: 0.004) }
            } catch { self.error = error.localizedDescription }
        }
        .onChange(of: campusID) { _,_ in selected = nil; if let campus { move(to: campus.coordinate,span: 0.018) } }
        .onChange(of: query) { _,_ in selected = nil }
        .alert("定位权限未开启",isPresented: $location.denied) {
            Button("打开设置") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
            Button("取消",role: .cancel) {}
        } message: { Text("你仍可查看地图和搜索地点。若需显示当前位置，请在系统设置中允许使用期间定位。") }
    }
    private func move(to coordinate: CLLocationCoordinate2D,span: Double) {
        let update = { camera = .region(.init(center: coordinate,span: .init(latitudeDelta: span,longitudeDelta: span))) }
        if reduceMotion { update() } else { withAnimation(.easeInOut(duration: 0.3),update) }
    }
}
