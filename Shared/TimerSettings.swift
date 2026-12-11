import Foundation

struct TimerSettings: Codable, Equatable {
    enum Mode: String, Codable, Hashable {
        case fixed
        case sun
    }

    var mode: Mode = .fixed
    var dayStartMinutes = 7 * 60
    var nightStartMinutes = 19 * 60
    var latitude: Double?
    var longitude: Double?

    private static let settingsKey = "daynighttimer.settings.v1"

    private static var defaults: UserDefaults {
        guard let group = Bundle.main.object(forInfoDictionaryKey: "DayNightTimerAppGroup") as? String else {
            return .standard
        }
        return UserDefaults(suiteName: group) ?? .standard
    }

    static func load() -> TimerSettings {
        guard let data = defaults.data(forKey: settingsKey),
              let settings = try? JSONDecoder().decode(Self.self, from: data) else {
            return Self()
        }
        return settings.validated
    }

    func save() {
        if let data = try? JSONEncoder().encode(validated) {
            Self.defaults.set(data, forKey: Self.settingsKey)
        }
    }

    var validated: Self {
        var copy = self
        if !(0..<1440).contains(dayStartMinutes) || !(0..<1440).contains(nightStartMinutes)
            || dayStartMinutes == nightStartMinutes {
            copy.dayStartMinutes = 7 * 60
            copy.nightStartMinutes = 19 * 60
        }
        if let latitude, let longitude, (-90...90).contains(latitude), (-180...180).contains(longitude) {
            copy.latitude = (latitude * 10).rounded() / 10
            copy.longitude = (longitude * 10).rounded() / 10
        } else {
            copy.latitude = nil
            copy.longitude = nil
            copy.mode = .fixed
        }
        return copy
    }
}
