import SwiftUI

/// Page one is the animal dial, page two says what to do now and what comes next.
struct WatchContentView: View {
    @ObservedObject var sync: PhoneSync
    @State private var showsTime = false
    #if DEBUG
    /// `-demoScreen next` opens page two at launch, for screenshots.
    @State private var page = UserDefaults.standard.string(forKey: "demoScreen") == "next" ? 1 : 0
    #else
    @State private var page = 0
    #endif

    var body: some View {
        TimelineView(.everyMinute) { context in
            let moment = ZodiacMoment(date: context.date)
            let day = DayState(routines: sync.routines, date: moment.date)
            let hint: LocalizedStringKey = showsTime ? "탭하면 동물 시계로 돌아갑니다" : "탭하면 정확한 시간을 봅니다"

            TabView(selection: $page) {
                DialView(
                    moment: moment,
                    nextMinutes: day.next?.minutes,
                    nextSymbol: day.next?.symbol,
                    minutesLeft: day.lastHourMinutes,
                    ink: Color(hex: 0xEEF0F4),
                    onInk: .ink,
                    showsTime: showsTime
                )
                .contentShape(Circle())
                .onTapGesture {
                    withAnimation(.easeInOut(duration: 0.55)) {
                        showsTime.toggle()
                    }
                }
                .accessibilityHidden(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(moment.title), \(moment.spokenTime)")
                .accessibilityHint(hint)
                .accessibilityAddTraits(.isButton)
                .ignoresSafeArea(edges: .bottom)
                .tag(0)

                VStack(alignment: .leading, spacing: 6) {
                    if let current = day.current {
                        if !day.isSleeping {
                            Text("지금")
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                        Label(day.isSleeping ? String(localized: "자는 시간") : current.name, systemImage: current.symbol)
                            .font(.title2.bold())
                            .padding(.bottom, 6)
                    }
                    if let next = day.next {
                        Text(day.lastHourMinutes == nil ? "다음" : "곧")
                            .font(.body)
                            .foregroundStyle(.secondary)
                        Label(next.name, systemImage: next.symbol)
                            .font(day.current == nil ? .title2.bold() : .headline)
                    }
                    if day.current == nil && day.next == nil {
                        Text(moment.title)
                            .font(.title2.bold())
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
                .tag(1)
            }
            .tabViewStyle(.verticalPage)
        }
    }
}

#Preview {
    WatchContentView(sync: PhoneSync())
}
