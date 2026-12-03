import Foundation
import CoreLocation

struct Campus: Identifiable, Decodable {
    let id: String
    let name: String
    let longitude: Double
    let latitude: Double
    let places: [CampusPlace]
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude,longitude: longitude) }
    static func load() throws -> [Campus] {
        guard let file = Bundle.main.url(forResource: "Campuses",withExtension: "json") else { throw ImportFailure.message("校园地点资源未打包。") }
        return try JSONDecoder().decode([Campus].self,from: Data(contentsOf: file))
    }
}
struct CampusPlace: Identifiable, Decodable, Hashable {
    let id: String
    let name: String
    let aliases: [String]
    let longitude: Double
    let latitude: Double
    let category: String
    var coordinate: CLLocationCoordinate2D { .init(latitude: latitude,longitude: longitude) }
    func matches(_ text: String) -> Bool {
        text.isEmpty || name.localizedCaseInsensitiveContains(text) || aliases.contains { $0.localizedCaseInsensitiveContains(text) }
    }
}
