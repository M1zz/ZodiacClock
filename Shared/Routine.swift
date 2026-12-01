import Foundation

/// One step of the day. Shown on the clock as an animal's time instead of a number.
struct Routine: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var symbol: String      // SF Symbol name
    var minutes: Int        // minutes since midnight, 0..<1440
    var isSleep: Bool = false

    var zodiac: Zodiac { Zodiac.at(minutes: minutes) }

    /// Clock time in the user's locale, for the places where numbers are shown.
    var timeText: String {
        let date = Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static let symbols: [String] = [
        "sun.max.fill", "fork.knife", "backpack.fill", "house.fill", "figure.play",
        "gamecontroller.fill", "book.fill", "tshirt.fill", "shower.fill", "bathtub.fill",
        "bed.double.fill", "moon.stars.fill", "star.fill", "heart.fill"
    ]

    static var defaults: [Routine] {
        [
            Routine(name: String(localized: "일어나기"), symbol: "sun.max.fill", minutes: 7 * 60),
            Routine(name: String(localized: "아침 먹기"), symbol: "fork.knife", minutes: 7 * 60 + 30),
            Routine(name: String(localized: "나가기"), symbol: "backpack.fill", minutes: 8 * 60 + 30),
            Routine(name: String(localized: "점심 먹기"), symbol: "fork.knife", minutes: 12 * 60),
            Routine(name: String(localized: "집에 오기"), symbol: "house.fill", minutes: 18 * 60 + 30),
            Routine(name: String(localized: "저녁 먹기"), symbol: "fork.knife", minutes: 19 * 60),
            Routine(name: String(localized: "씻기"), symbol: "shower.fill", minutes: 22 * 60),
            Routine(name: String(localized: "잠자기"), symbol: "moon.stars.fill", minutes: 23 * 60, isSleep: true)
        ]
    }
}

/// Where the user is in the day right now.
struct DayState {
    let current: Routine?
    let next: Routine?
    /// 0...1, how far we are from `current` toward `next`.
    let progress: Double

    var isSleeping: Bool { current?.isSleep ?? false }

    init(routines: [Routine], minutes: Int) {
        let sorted = routines.sorted { $0.minutes < $1.minutes }
        guard let first = sorted.first, let last = sorted.last else {
            current = nil
            next = nil
            progress = 0
            return
        }
        // Before the first routine of the day we are still in yesterday's last one.
        let current = sorted.last(where: { $0.minutes <= minutes }) ?? last
        let next = sorted.first(where: { $0.minutes > minutes }) ?? first

        var span = (next.minutes - current.minutes + 1440) % 1440
        if span == 0 { span = 1440 }
        let elapsed = (minutes - current.minutes + 1440) % 1440

        self.current = current
        self.next = next
        self.progress = min(max(Double(elapsed) / Double(span), 0), 1)
    }
}

/// Routines on disk. Kept in the app group so the widgets read the same list as the app.
enum RoutineStorage {
    static let appGroup = "group.com.leeo.ZodiacClock"
    private static let key = "routines.v2"

    static var defaults: UserDefaults { UserDefaults(suiteName: appGroup) ?? .standard }

    static func load() -> [Routine] {
        if let data = defaults.data(forKey: key), let saved = decode(data) {
            return saved
        }
        return Routine.defaults
    }

    static func save(_ routines: [Routine]) {
        if let data = encode(routines) {
            defaults.set(data, forKey: key)
        }
    }

    static func encode(_ routines: [Routine]) -> Data? {
        try? JSONEncoder().encode(routines)
    }

    static func decode(_ data: Data) -> [Routine]? {
        try? JSONDecoder().decode([Routine].self, from: data)
    }
}
