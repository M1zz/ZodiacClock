import AppIntents
import Foundation

/// "지금 뭐 할 시간이야?"에 앱을 열지 않고 답한다.
struct NowAndNextIntent: AppIntent {
    static let title: LocalizedStringResource = "지금 할 일"
    static let description = IntentDescription("지금 할 일과와 다음 일과를 알려 줍니다.")

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let day = DayState(routines: RoutineStorage.load(), date: .now)
        var parts: [String] = []
        if let current = day.current { parts.append(String(localized: "지금은 \(current.name)")) }
        if let next = day.next { parts.append(String(localized: "다음은 \(next.name)")) }
        let answer = parts.isEmpty ? String(localized: "앞으로 하루 안에 일과가 없어요.") : parts.joined(separator: ", ")
        return .result(value: answer, dialog: "\(answer)")
    }
}

struct ClockShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: NowAndNextIntent(), phrases: ["What should I do now in \(.applicationName)"],
                    shortTitle: "지금 할 일", systemImageName: "clock")
    }
}
