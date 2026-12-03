import Foundation
import CoreLocation

// MARK: - 目录模型

/// 一个分区（由站点目录 `catalog.json` 驱动，站点新增分区即可自动跟随）。
struct ChargingPileArea: Identifiable, Hashable {
    let key: String      // 站点分区键（chaohui / zhu / b20 …）
    let name: String     // 短名
    let location: String // 分区全名（渭水-北门），即 areaId

    var id: String { location }
    var label: String { name.isEmpty ? location : name }
    var campusId: String { Self.campusId(for: location) }
    var campusLabel: String { Self.campusLabel(for: location) }

    static func campusId(for location: String) -> String {
        switch prefix(of: location) {
        case "渭水": return "weishui"
        case "北院", "南院": return "beiyuan"
        case "雁塔": return "yanta"
        case "小寨": return "xiaozhai"
        default: return ""
        }
    }

    static func campusLabel(for location: String) -> String {
        switch prefix(of: location) {
        case "渭水": return "渭水校区"
        case "北院", "南院": return "校本部"
        case "雁塔": return "雁塔校区"
        case "小寨": return "小寨校区"
        default: return location
        }
    }

    private static func prefix(of location: String) -> String {
        location.split(separator: "-", maxSplits: 1, omittingEmptySubsequences: true).first.map(String.init) ?? location
    }
}

/// 一台充电桩设备。
struct ChargingPileDevice: Identifiable {
    let id: String
    let code: String   // 桩号（TY-01 / A03 / E-24 …）
    let name: String
    let area: ChargingPileArea
    let source: String // "zm"（住芒，缺省）或 "lvcc"（驴充充）
    let portCount: Int
    let coordinate: CLLocationCoordinate2D? // WGS84（已从 GCJ-02 转换）
}

/// 单个插座。站点口径：0 空闲 / 1 占用 / 其余（异常、离线）为 2。
struct ChargingPileSlot: Identifiable, Hashable {
    let slotId: Int
    let status: Int
    var id: Int { slotId }
    var isFree: Bool { status == 0 }
    var isOccupied: Bool { status == 1 }
}

/// 一台设备的实时状态。
struct ChargingPileDeviceStatus {
    let slots: [ChargingPileSlot]
    let fetchedAt: Date
    var freeSlots: Int { slots.filter(\.isFree).count }
    var occupiedSlots: Int { slots.filter(\.isOccupied).count }
    var otherSlots: Int { slots.count - freeSlots - occupiedSlots }
}

enum ChargingPileAvailability { case unknown, free, occupied }

// MARK: - 目录文档

struct ChargingPileCatalog {
    let siteVersion: String
    let areas: [ChargingPileArea]
    let devices: [ChargingPileDevice]

    private let deviceByID: [String: ChargingPileDevice]

    init(areas: [ChargingPileArea], devices: [ChargingPileDevice], siteVersion: String = "") {
        self.areas = areas
        self.devices = devices
        self.siteVersion = siteVersion
        self.deviceByID = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, $0) })
    }

    func device(_ id: String) -> ChargingPileDevice? { deviceByID[id] }
    func devices(in area: ChargingPileArea) -> [ChargingPileDevice] { devices.filter { $0.area.id == area.id } }

    /// 解析站点 `catalog.json`（schema 1）。单条脏数据丢弃，整体结构不合法才拒绝。
    static func parse(_ data: Data) throws -> ChargingPileCatalog {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["schema"] as? NSNumber)?.intValue == 1 else {
            throw ParseError.unsupportedSchema
        }
        let areas = parseAreas(root["areas"] as? [Any] ?? [])
        let areaByLocation = Dictionary(uniqueKeysWithValues: areas.map { ($0.location, $0) })
        let areaByKey = Dictionary(uniqueKeysWithValues: areas.map { ($0.key, $0) })

        var devices: [ChargingPileDevice] = []
        for raw in (root["devices"] as? [Any] ?? []) {
            guard let map = raw as? [String: Any],
                  let id = map["id"] as? String, !id.isEmpty,
                  let code = map["code"] as? String, !code.isEmpty else { continue }
            let areaKey = map["area"] as? String ?? ""
            let location = map["location"] as? String ?? ""
            let area = areaByLocation[location] ?? areaByKey[areaKey] ?? ChargingPileArea(key: areaKey, name: location, location: location)

            var coordinate: CLLocationCoordinate2D?
            if let lng = number(map["lng"]), let lat = number(map["lat"]) {
                let wgs = GeoTransform.wgs84(fromGCJ02Lng: lng, lat: lat)
                coordinate = CLLocationCoordinate2D(latitude: wgs.latitude, longitude: wgs.longitude)
            }
            devices.append(ChargingPileDevice(
                id: id, code: code, name: map["name"] as? String ?? code,
                area: area, source: map["src"] as? String ?? "zm",
                portCount: (map["ports"] as? NSNumber)?.intValue ?? 4, coordinate: coordinate))
        }
        guard !areas.isEmpty, !devices.isEmpty else { throw ParseError.empty }
        return ChargingPileCatalog(areas: areas, devices: devices, siteVersion: root["siteVersion"] as? String ?? "")
    }

    private static func parseAreas(_ raw: [Any]) -> [ChargingPileArea] {
        raw.compactMap { item in
            guard let map = item as? [String: Any],
                  let location = map["location"] as? String, !location.isEmpty else { return nil }
            return ChargingPileArea(key: map["key"] as? String ?? location,
                                    name: map["name"] as? String ?? location,
                                    location: location)
        }
    }

    enum ParseError: Error { case unsupportedSchema, empty }
}

// MARK: - 快照 / 逐台查询

/// `/api/snap?area=all` 的结果：按分区给出逐台插座状态（分钟级采样，用于铺满首屏）。
struct ChargingPileSnapshot {
    struct Area {
        let key: String
        let devices: [String: [ChargingPileSlot]]
        let sampledAt: Date?
    }
    let areas: [Area]

    static func parse(_ data: Data) throws -> ChargingPileSnapshot {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawAreas = root["areas"] as? [Any], !rawAreas.isEmpty else {
            throw ParseError.malformed
        }
        var out: [Area] = []
        for item in rawAreas {
            guard let map = item as? [String: Any],
                  let key = map["key"] as? String, !key.isEmpty,
                  let snapshot = map["snapshot"] as? [String: Any],
                  let rawDevices = snapshot["devices"] as? [String: Any] else { continue }
            var devices: [String: [ChargingPileSlot]] = [:]
            for (id, value) in rawDevices {
                guard let v = value as? [String: Any],
                      let slots = decodePorts(v["p"] as? String, portCount: (v["n"] as? NSNumber)?.intValue) else { continue }
                devices[id] = slots
            }
            if !devices.isEmpty {
                let at = (snapshot["at"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) }
                out.append(Area(key: key, devices: devices, sampledAt: at))
            }
        }
        guard !out.isEmpty else { throw ParseError.malformed }
        return ChargingPileSnapshot(areas: out)
    }

    /// 快照端口紧凑串：`'0'` 空闲，其余按占用；标称口数不足时按「其他」补齐。
    static func decodePorts(_ p: String?, portCount: Int?) -> [ChargingPileSlot]? {
        guard let p, !p.isEmpty, p.count <= 20 else { return nil }
        var slots = p.enumerated().map { ChargingPileSlot(slotId: $0.offset + 1, status: $0.element == "0" ? 0 : 1) }
        if let portCount, portCount > slots.count {
            slots.append(contentsOf: ((slots.count + 1)...portCount).map { ChargingPileSlot(slotId: $0, status: 2) })
        }
        return slots
    }

    enum ParseError: Error { case malformed }
}

/// `/api/pile` 的单台结果。
enum ChargingPileQueryResult {
    case slots([ChargingPileSlot])
    case failure(String)

    static func parse(_ data: Data) throws -> [String: ChargingPileQueryResult] {
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              (root["ok"] as? NSNumber)?.boolValue == true,
              let results = root["results"] as? [String: Any] else {
            throw ParseError.malformed
        }
        var out: [String: ChargingPileQueryResult] = [:]
        for (id, value) in results {
            guard let record = value as? [String: Any] else { continue }
            if truthy(record["auth"]) {
                out[id] = .failure("共享凭证暂不可用，请稍后重试。"); continue
            }
            if let err = record["error"] as? String, !err.isEmpty {
                out[id] = .failure("设备状态未知"); continue
            }
            guard let ports = record["ports"] as? [Any], !ports.isEmpty, ports.count <= 20 else {
                out[id] = .failure("设备状态未知"); continue
            }
            var slots: [ChargingPileSlot] = []
            var ok = true
            for item in ports {
                guard let m = item as? [String: Any],
                      let num = (m["num"] as? NSNumber)?.intValue,
                      let state = (m["state"] as? NSNumber)?.intValue else { ok = false; break }
                slots.append(ChargingPileSlot(slotId: num, status: state == 0 ? 0 : (state == 1 ? 1 : 2)))
            }
            out[id] = ok ? .slots(slots) : .failure("设备状态未知")
        }
        return out
    }

    enum ParseError: Error { case malformed }
}

// MARK: - 通用取值

private func number(_ value: Any?) -> Double? {
    if let n = value as? NSNumber { return n.doubleValue }
    return nil
}

private func truthy(_ value: Any?) -> Bool {
    if let b = value as? NSNumber { return b.boolValue }
    if let s = value as? String { return !s.isEmpty }
    return false
}

// MARK: - GCJ-02 → WGS84

/// 站点/高德底图使用 GCJ-02，Apple 地图使用 WGS84；直接叠加会偏移 400~600 米。
enum GeoTransform {
    static func wgs84(fromGCJ02Lng lng: Double, lat: Double) -> (latitude: Double, longitude: Double) {
        var wgsLng = lng, wgsLat = lat
        for _ in 0..<3 {
            let d = delta(lng: wgsLng, lat: wgsLat)
            wgsLng = lng - d.lng
            wgsLat = lat - d.lat
        }
        return (wgsLat, wgsLng)
    }

    private static func delta(lng: Double, lat: Double) -> (lat: Double, lng: Double) {
        let a = 6378245.0, ee = 0.00669342162296594323
        let dLat = transformLat(lng - 105.0, y: lat - 35.0)
        let dLng = transformLng(lng - 105.0, y: lat - 35.0)
        let radLat = lat / 180.0 * Double.pi
        var magic = sin(radLat)
        magic = 1 - ee * magic * magic
        let sqrtMagic = sqrt(magic)
        return (lat: (dLat * 180.0) / ((a * (1 - ee)) / (magic * sqrtMagic) * Double.pi),
                lng: (dLng * 180.0) / (a / sqrtMagic * cos(radLat) * Double.pi))
    }

    private static func transformLat(_ x: Double, y: Double) -> Double {
        var ret = -100.0 + 2.0 * x + 3.0 * y + 0.2 * y * y + 0.1 * x * y + 0.2 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * Double.pi) + 20.0 * sin(2.0 * x * Double.pi)) * 2.0 / 3.0
        ret += (20.0 * sin(y * Double.pi) + 40.0 * sin(y / 3.0 * Double.pi)) * 2.0 / 3.0
        ret += (160.0 * sin(y / 12.0 * Double.pi) + 320.0 * sin(y * Double.pi / 30.0)) * 2.0 / 3.0
        return ret
    }

    private static func transformLng(_ x: Double, y: Double) -> Double {
        var ret = 300.0 + x + 2.0 * y + 0.1 * x * x + 0.1 * x * y + 0.1 * sqrt(abs(x))
        ret += (20.0 * sin(6.0 * x * Double.pi) + 20.0 * sin(2.0 * x * Double.pi)) * 2.0 / 3.0
        ret += (20.0 * sin(x * Double.pi) + 40.0 * sin(x / 3.0 * Double.pi)) * 2.0 / 3.0
        ret += (150.0 * sin(x / 12.0 * Double.pi) + 300.0 * sin(x / 30.0 * Double.pi)) * 2.0 / 3.0
        return ret
    }
}
