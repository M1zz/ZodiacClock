import SwiftUI

struct ContentView: View {
    @StateObject private var store = RoutineStore()
    @StateObject private var timer = TimerStore()
    @State private var showsTime = false
    @State private var showRoutines = false
    @State private var showTimer = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let moment = ZodiacMoment(date: context.date)
            let day = store.state(at: moment.date)

            // Light while the sun is up, night sky once it has set, darkest during sleep.
            let ground: Color = day.isSleeping ? .sleepGround : (moment.isDaytime ? .ground : .nightGround)
            let onDark = day.isSleeping || !moment.isDaytime

            ZStack {
                ground
                    .ignoresSafeArea()
                    .animation(.easeInOut(duration: 1.5), value: ground)

                VStack(spacing: 12) {
                    ClockCard(moment: moment, day: day, showsTime: showsTime) {
                        withAnimation(.easeInOut(duration: 0.55)) {
                            showsTime.toggle()
                        }
                    }

                    HStack(spacing: 12) {
                        barButton(timerTitle(now: context.date), systemImage: "timer", onDark: onDark) {
                            showTimer = true
                        }
                        barButton("일과", systemImage: "list.bullet", onDark: onDark) {
                            showRoutines = true
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showRoutines) {
            RoutineEditorView(store: store)
        }
        .sheet(isPresented: $showTimer) {
            TimerView(timer: timer)
        }
        #if DEBUG
        // `-demoScreen timer` or `-demoScreen routines` opens a sheet at launch, for screenshots.
        .onAppear {
            let screen = UserDefaults.standard.string(forKey: "demoScreen")
            showTimer = screen == "timer"
            showRoutines = screen == "routines"
        }
        #endif
    }

    private func timerTitle(now: Date) -> LocalizedStringKey {
        if timer.isFinished(at: now) {
            return "시간 끝"
        }
        if timer.isRunning(at: now) {
            return "\(timer.minutesLeft(at: now))분 남음"
        }
        return "타이머"
    }

    private func barButton(_ title: LocalizedStringKey, systemImage: String, onDark: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.headline)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(onDark ? Color.white : Color.ink)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(onDark ? Color.white.opacity(0.14) : Color.white, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Animal clock + routine. Numbers only appear in the middle of the dial after a tap.

struct ClockCard: View {
    let moment: ZodiacMoment
    let day: DayState
    let showsTime: Bool
    let onDialTap: () -> Void

    var body: some View {
        let sleeping = day.isSleeping
        let primary: Color = sleeping ? .white : .ink
        let secondary: Color = sleeping ? Color.white.opacity(0.7) : .subtle
        let hint: LocalizedStringKey = showsTime ? "탭하면 동물 시계로 돌아갑니다" : "탭하면 정확한 시간을 봅니다"

        VStack(spacing: 16) {
            DialView(
                moment: moment,
                nextMinutes: day.next?.minutes,
                nextSymbol: day.next?.symbol,
                minutesLeft: day.lastHourMinutes,
                ink: sleeping ? Color(hex: 0xEEF0F4) : .ink,
                onInk: sleeping ? .ink : .white,
                showsTime: showsTime
            )
            .layoutPriority(1)
            .contentShape(Circle())
            .onTapGesture(perform: onDialTap)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenSummary)
            .accessibilityHint(hint)
            .accessibilityAddTraits(.isButton)

            // One thing in big letters: what is happening now, or else what comes next.
            VStack(spacing: 4) {
                if let current = day.current {
                    if !sleeping {
                        Text("지금")
                            .font(.title3.bold())
                            .foregroundStyle(secondary)
                    }
                    headline(sleeping ? String(localized: "자는 시간") : current.name, symbol: current.symbol)
                } else if let next = day.next {
                    Text(nextLabel)
                        .font(.title3.bold())
                        .foregroundStyle(secondary)
                    headline(next.name, symbol: next.symbol)
                } else {
                    headline(moment.title, symbol: nil)
                }
                Text(showsTime ? moment.subtitle : moment.title)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            // What comes after the current routine.
            if day.current != nil, let next = day.next {
                HStack(spacing: 8) {
                    Text(nextLabel)
                        .foregroundStyle(secondary)
                    Image(systemName: next.symbol)
                    Text(next.name)
                    if showsTime {
                        Text(next.timeText)
                            .foregroundStyle(secondary)
                            .monospacedDigit()
                    }
                }
                .font(.title3.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            }
        }
        .foregroundStyle(primary)
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(sleeping ? Color.ink : Color.white, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
    }

    private var nextLabel: LocalizedStringKey { day.lastHourMinutes == nil ? "다음" : "곧" }

    private func headline(_ text: String, symbol: String?) -> some View {
        HStack(spacing: 10) {
            if let symbol {
                Image(systemName: symbol)
            }
            Text(text)
        }
        .font(.system(size: 34, weight: .black))
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    private var spokenSummary: String {
        var parts: [String] = []
        if let current = day.current {
            parts.append(String(localized: "지금은 \(current.name)"))
        }
        parts.append(moment.title)
        if let next = day.next, let left = day.lastHourMinutes {
            parts.append(String(localized: "\(next.name)까지 \(left)분 남음"))
        } else if let next = day.next {
            parts.append(String(localized: "다음은 \(next.name)"))
        }
        parts.append(moment.spokenTime)
        return parts.joined(separator: ", ")
    }
}

#Preview {
    ContentView()
}
