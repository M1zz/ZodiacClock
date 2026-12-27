import Foundation

/// One step of the day.
struct Routine: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var symbol: String      // SF Symbol name
    var minutes: Int        // minutes since midnight, 0..<1440
    var isSleep: Bool = false
    /// Days it happens on, as `Calendar` weekdays (1 = Sunday ... 7 = Saturday).
    var weekdays: Set<Int> = Routine.everyDay
    /// Shows the hour before it shrinking away. For the routines that must not come as a surprise.
    var hasCountdown: Bool = true

    static let everyDay = Set(1...7)
    static let workdays = Set(2...6)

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
            Routine(name: String(localized: "일어나기"), symbol: "sun.max.fill", minutes: 7 * 60, hasCountdown: false),
            Routine(name: String(localized: "아침 먹기"), symbol: "fork.knife", minutes: 7 * 60 + 30, hasCountdown: false),
            Routine(name: String(localized: "나가기"), symbol: "backpack.fill", minutes: 8 * 60 + 30, weekdays: workdays),
            Routine(name: String(localized: "점심 먹기"), symbol: "fork.knife", minutes: 12 * 60, hasCountdown: false),
            Routine(name: String(localized: "집에 오기"), symbol: "house.fill", minutes: 18 * 60 + 30, weekdays: workdays, hasCountdown: false),
            Routine(name: String(localized: "저녁 먹기"), symbol: "fork.knife", minutes: 19 * 60, hasCountdown: false),
            Routine(name: String(localized: "씻기"), symbol: "shower.fill", minutes: 22 * 60, hasCountdown: false),
            Routine(name: String(localized: "잠자기"), symbol: "moon.stars.fill", minutes: 23 * 60, isSleep: true)
        ]
    }
}

extension Routine {
    /// Lists saved by older versions lack the newer keys: those routines happen every day and count down.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(UUID.self, forKey: .id)
        name = try values.decode(String.self, forKey: .name)
        symbol = try values.decode(String.self, forKey: .symbol)
        minutes = try values.decode(Int.self, forKey: .minutes)
        isSleep = try values.decode(Bool.self, forKey: .isSleep)
        weekdays = try values.decodeIfPresent(Set<Int>.self, forKey: .weekdays) ?? Self.everyDay
        hasCountdown = try values.decodeIfPresent(Bool.self, forKey: .hasCountdown) ?? true
    }
}

/// Where the user is in the day right now.
struct DayState {
    /// The routine happening now. Nil once it has been a while since it started: a finished routine must not still read as "now".
    let current: Routine?
    /// The next routine, if it starts within a day. One that counts down takes over for its last hour,
    /// even if something smaller comes first: the hour before leaving must not be hidden by brushing teeth.
    let next: Routine?
    /// Minutes until `next` starts, 1...1440. Zero when there is no next routine.
    let minutesLeft: Int

    /// How long a routine counts as "now" after it starts.
    static let nowMinutes = 60
    /// Sleep lasts until the next routine, but never longer than this.
    static let longestSleep = 12 * 60

    var isSleeping: Bool { current?.isSleep ?? false }

    /// Set only during the last hour before a routine that counts down, when it is time to feel the time running out.
    /// Never during sleep: a countdown to waking up would only be a worry.
    var lastHourMinutes: Int? {
        next?.hasCountdown == true && !isSleeping && minutesLeft <= 60 ? minutesLeft : nil
    }

    init(routines: [Routine], date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        let week = 7 * 1440
        let now = ((parts.weekday ?? 1) - 1) * 1440 + (parts.hour ?? 0) * 60 + (parts.minute ?? 0)

        // Every start in the week, as minutes before and after now.
        let starts = routines.flatMap { routine in
            routine.weekdays.map { day -> (routine: Routine, ago: Int, ahead: Int) in
                let ago = (now - (day - 1) * 1440 - routine.minutes + 2 * week) % week
                return (routine, ago, week - ago)
            }
        }

        let latest = starts.min { $0.ago < $1.ago }
        let limit = latest?.routine.isSleep == true ? Self.longestSleep : Self.nowMinutes
        current = latest.flatMap { $0.ago < limit ? $0.routine : nil }

        let ahead = starts.filter { $0.ahead <= 1440 }.sorted { $0.ahead < $1.ahead }
        let countdown = current?.isSleep == true ? nil : ahead.first { $0.routine.hasCountdown && $0.ahead <= 60 }
        let upcoming = countdown ?? ahead.first
        next = upcoming?.routine
        minutesLeft = upcoming?.ahead ?? 0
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
