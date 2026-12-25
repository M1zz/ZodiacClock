import SwiftUI

/// One of the twelve earthly branches. Each covers a two-hour block of the day.
struct Zodiac: Identifiable {
    let id: Int          // 0 = 자(rat) ... 11 = 해(pig)
    let branch: String   // 자, 축, 인 ...
    let hanja: String
    let animal: String
    let color: Color
    let range: String

    /// Name of the vector image in the asset catalog.
    var imageName: String { "z\(id)" }

    /// Position on the 24-hour dial. Noon (말) sits at the top, midnight (쥐) at the bottom.
    /// 0° points right, values grow clockwise (SwiftUI convention).
    var dialDegrees: Double { Double(id - 6) * 30 - 90 }

    static let all: [Zodiac] = [
        Zodiac(id: 0, branch: String(localized: "자", comment: "Earthly branch name (rat)"), hanja: "子", animal: String(localized: "쥐"), color: Color(hex: 0x1C2147), range: String(localized: "밤 11시 ~ 새벽 1시")),
        Zodiac(id: 1, branch: String(localized: "축", comment: "Earthly branch name (ox)"), hanja: "丑", animal: String(localized: "소"), color: Color(hex: 0x3D3A8C), range: String(localized: "새벽 1시 ~ 3시")),
        Zodiac(id: 2, branch: String(localized: "인", comment: "Earthly branch name (tiger)"), hanja: "寅", animal: String(localized: "호랑이"), color: Color(hex: 0x2F6FB5), range: String(localized: "새벽 3시 ~ 5시")),
        Zodiac(id: 3, branch: String(localized: "묘", comment: "Earthly branch name (rabbit)"), hanja: "卯", animal: String(localized: "토끼"), color: Color(hex: 0xE07A9B), range: String(localized: "아침 5시 ~ 7시")),
        Zodiac(id: 4, branch: String(localized: "진", comment: "Earthly branch name (dragon)"), hanja: "辰", animal: String(localized: "용"), color: Color(hex: 0x3FA796), range: String(localized: "아침 7시 ~ 9시")),
        Zodiac(id: 5, branch: String(localized: "사", comment: "Earthly branch name (snake)"), hanja: "巳", animal: String(localized: "뱀"), color: Color(hex: 0xA4C639), range: String(localized: "오전 9시 ~ 11시")),
        Zodiac(id: 6, branch: String(localized: "오", comment: "Earthly branch name (horse)"), hanja: "午", animal: String(localized: "말"), color: Color(hex: 0xF6C833), range: String(localized: "낮 11시 ~ 1시")),
        Zodiac(id: 7, branch: String(localized: "미", comment: "Earthly branch name (sheep)"), hanja: "未", animal: String(localized: "양"), color: Color(hex: 0xF08A4B), range: String(localized: "오후 1시 ~ 3시")),
        Zodiac(id: 8, branch: String(localized: "신", comment: "Earthly branch name (monkey)"), hanja: "申", animal: String(localized: "원숭이"), color: Color(hex: 0xD1553F), range: String(localized: "오후 3시 ~ 5시")),
        Zodiac(id: 9, branch: String(localized: "유", comment: "Earthly branch name (rooster)"), hanja: "酉", animal: String(localized: "닭"), color: Color(hex: 0xB03A6B), range: String(localized: "저녁 5시 ~ 7시")),
        Zodiac(id: 10, branch: String(localized: "술", comment: "Earthly branch name (dog)"), hanja: "戌", animal: String(localized: "개"), color: Color(hex: 0x7B3F98), range: String(localized: "저녁 7시 ~ 9시")),
        Zodiac(id: 11, branch: String(localized: "해", comment: "Earthly branch name (pig)"), hanja: "亥", animal: String(localized: "돼지"), color: Color(hex: 0x4A2C6B), range: String(localized: "밤 9시 ~ 11시"))
    ]
}

/// Everything the UI needs to know about a single point in time.
struct ZodiacMoment {
    let date: Date
    let hour: Int
    let minute: Int
    let second: Int
    let current: Zodiac
    let next: Zodiac
    /// Minutes elapsed inside the current two-hour block (0..<120).
    let minutesInto: Int

    init(date realDate: Date, calendar: Calendar = .current) {
        #if DEBUG
        let date = DemoClock.adjust(realDate)
        #else
        let date = realDate
        #endif
        let parts = calendar.dateComponents([.hour, .minute, .second], from: date)
        let h = parts.hour ?? 0
        let m = parts.minute ?? 0
        let s = parts.second ?? 0
        // 자시 starts at 23:00, so shift by one hour before dividing into blocks.
        let shifted = (h * 60 + m + 60) % 1440
        let index = shifted / 120

        self.date = date
        self.hour = h
        self.minute = m
        self.second = s
        self.current = Zodiac.all[index]
        self.next = Zodiac.all[(index + 1) % 12]
        self.minutesInto = shifted % 120
    }

    var minutesOfDay: Int { hour * 60 + minute }

    /// Whether the sun is up: 06:00 until 18:00, the upper half of the dial.
    var isDaytime: Bool { (360..<1080).contains(minutesOfDay) }

    /// Hand rotation, 0° = straight up (noon), clockwise.
    var handDegrees: Double {
        let minutes = Double(hour * 60 + minute) + Double(second) / 60
        return (minutes - 720) / 4
    }

    var title: String { String(localized: "\(current.animal)의 시간") }

    var subtitle: String { String(localized: "\(current.branch)시(\(current.hanja)時) · \(current.range)") }

    // MARK: Exact time (back face)

    var meridiem: String { hour < 12 ? String(localized: "오전") : String(localized: "오후") }

    var hourMinuteText: String {
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        return String(format: "%d:%02d", h12, minute)
    }

    var spokenTime: String {
        date.formatted(date: .omitted, time: .shortened)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }

    static let ink = Color(hex: 0x171923)
    static let ground = Color(hex: 0xEEF0F4)
    static let subtle = Color(hex: 0x4A5060)
    /// Screen background while the sun is down.
    static let nightGround = Color(hex: 0x161B3A)
    /// Screen background during sleep time.
    static let sleepGround = Color(hex: 0x0B0C12)
}

#if DEBUG
/// `-demoMinutes 505` makes the clock start at 8:25 on a Monday, for screenshots.
enum DemoClock {
    private static let shift: TimeInterval = {
        guard UserDefaults.standard.object(forKey: "demoMinutes") != nil else { return 0 }
        let minutes = UserDefaults.standard.integer(forKey: "demoMinutes")
        let when = DateComponents(hour: minutes / 60, minute: minutes % 60, weekday: 2)
        let start = Calendar.current.nextDate(after: .now, matching: when, matchingPolicy: .nextTime) ?? .now
        return start.timeIntervalSinceNow
    }()

    static func adjust(_ date: Date) -> Date { date.addingTimeInterval(shift) }
}
#endif
