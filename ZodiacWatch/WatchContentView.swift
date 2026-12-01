import SwiftUI

/// Page one is the animal dial, page two says what to do now and what comes next.
struct WatchContentView: View {
    @ObservedObject var sync: PhoneSync
    @State private var showsTime = false

    var body: some View {
        TimelineView(.everyMinute) { context in
            let moment = ZodiacMoment(date: context.date)
            let day = DayState(routines: sync.routines, minutes: moment.minutesOfDay)
            let hint: LocalizedStringKey = showsTime ? "탭하면 동물 시계로 돌아갑니다" : "탭하면 정확한 시간을 봅니다"

            TabView {
                DialView(
                    moment: moment,
                    nextMinutes: day.next?.minutes,
                    nextSymbol: day.next?.symbol,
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

                VStack(alignment: .leading, spacing: 6) {
                    if let current = day.current {
                        Label(day.isSleeping ? String(localized: "자는 시간") : current.name, systemImage: current.symbol)
                            .font(.title3.bold())
                    }
                    Text(moment.title)
                        .font(.body)
                        .foregroundStyle(.secondary)

                    if let next = day.next {
                        ProgressView(value: day.progress)
                            .tint(moment.current.color)
                            .padding(.vertical, 4)
                        Text("다음은 \(next.zodiac.animal) 시간에")
                            .font(.body)
                            .foregroundStyle(.secondary)
                        Label(next.name, systemImage: next.symbol)
                            .font(.headline)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8)
            }
            .tabViewStyle(.verticalPage)
        }
    }
}

#Preview {
    WatchContentView(sync: PhoneSync())
}
