import ActivityKit
import Foundation

/// رحلة اليوم في الجزيرة الديناميكية وعلى شاشة القفل
struct FlightActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var gate: String
        var seat: String
        var boarding: Date?
    }
    var doc: UUID
    var from: String
    var to: String
    var fromCode: String
    var toCode: String
    var number: String
    var depart: Date
    var arrive: Date
    var departText: String
    var arriveText: String
}
