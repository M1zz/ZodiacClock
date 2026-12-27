import SwiftUI

struct ContentView: View {
    @StateObject private var store = RoutineStore()
    @StateObject private var timer = TimerStore()
    @State private var showsTime = false
    @State private var showRoutines = false
    @State private var showTimer = false
    @State private var showStand = false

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
                        barButton("세워 두기", systemImage: "arrow.up.left.and.arrow.down.right", onDark: onDark) {
                            showStand = true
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
        .fullScreenCover(isPresented: $showStand) {
            StandView(store: store, timer: timer)
        }
        #if DEBUG
        // `-demoScreen timer` `routines` or `stand` opens that screen at launch, for screenshots.
        .onAppear {
            let screen = UserDefaults.standard.string(forKey: "demoScreen")
            showTimer = screen == "timer"
            showRoutines = screen == "routines"
            showStand = screen == "stand"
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
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                Text(title)
                    .monospacedDigit()
            }
            .font(.headline)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(onDark ? Color.white : Color.ink)
            .frame(maxWidth: .infinity, minHeight: 64)
            .background(onDark ? Color.white.opacity(0.14) : Color.white, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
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

            DayWords(moment: moment, day: day, showsTime: showsTime)
        }
        .foregroundStyle(sleeping ? Color.white : Color.ink)
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(sleeping ? Color.ink : Color.white, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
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
