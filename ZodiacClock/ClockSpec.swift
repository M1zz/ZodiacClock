import Foundation
import LeeoKit

/// LeeoKit 계약. 의견 · 리뷰 요청 · 사용 통계 · 크래시 진단 · 백업이 여기서 켜진다.
/// 일과는 보내지 않는다.
enum ClockSpec: LeeoAppSpec {
    static let appName = "십이지 시계"
    static let developerEmail = "leeo@kakao.com"
    static let appGroups = [RoutineStorage.appGroup]

    static let feedback = LeeoFeedbackConfig(
        containerIdentifier: "iCloud.com.Ysoup.FeedbackHub",
        appIdentifier: "com.leeo.ZodiacClock"
    )

    private static let isKorean = Bundle.main.preferredLocalizations.first == "ko"
    static let legal = LeeoLegalConfig(
        privacyURL: URL(string: "https://m1zz.github.io/ZodiacClock/\(isKorean ? "ko/" : "")privacy.html")!,
        supportURL: URL(string: "https://m1zz.github.io/ZodiacClock/\(isKorean ? "ko/" : "")support.html")!,
        createsAccounts: false
    )

    static let monetization = LeeoMonetization.free
    static let analytics: any LeeoAnalytics = LeeoUsageAnalytics(spec: ClockSpec.self)

    static let capabilities = LeeoCapabilities(
        implemented: [.crashReporting, .analytics, .feedbackChannel, .policyLinks, .supportPage, .darkMode, .automatedTests],
        notApplicable: [.accountDeletion: "계정이 없다."]
    )

    /// 앞으로 만들 기능. id 는 바꾸지 않는다.
    static var roadmap: [LeeoRoadmapItem] {[
        .init(id: "timer.long", status: .planned,
              title: String(localized: "한 시간 넘는 타이머"),
              detail: String(localized: "60분보다 긴 시간도 눈으로 봅니다.")),
        .init(id: "watch.timer", status: .planned,
              title: String(localized: "Apple Watch 타이머"),
              detail: String(localized: "손목에서도 남은 시간이 줄어드는 모습을 봅니다.")),
    ]}
}
