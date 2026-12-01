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
            let day = store.state(at: moment.minutesOfDay)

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

            // What to do now
            VStack(spacing: 4) {
                if let current = day.current {
                    HStack(spacing: 10) {
                        Image(systemName: current.symbol)
                        Text(sleeping ? String(localized: "자는 시간") : current.name)
                    }
                    .font(.system(size: 34, weight: .black))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                } else {
                    Text(moment.title)
                        .font(.system(size: 34, weight: .black))
                }
                Text(showsTime ? moment.subtitle : moment.title)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            // What comes next, and how far away it is
            if let next = day.next {
                VStack(spacing: 10) {
                    JourneyBar(
                        progress: day.progress,
                        animal: moment.current,
                        goalSymbol: next.symbol,
                        track: sleeping ? Color.white.opacity(0.15) : Color.ground
                    )

                    HStack(spacing: 10) {
                        Image(next.zodiac.imageName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 30, height: 30)
                            .padding(5)
                            .background(next.zodiac.color, in: Circle())
                        Text("다음은 \(next.zodiac.animal) 시간에")
                            .foregroundStyle(secondary)
                        Text(next.name)
                            .fontWeight(.bold)
                        if showsTime {
                            Text(next.timeText)
                                .foregroundStyle(secondary)
                                .monospacedDigit()
                        }
                        Spacer(minLength: 0)
                    }
                    .font(.system(size: 17))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                }
            }
        }
        .foregroundStyle(primary)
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
        if let next = day.next {
            parts.append(String(localized: "다음은 \(next.zodiac.animal) 시간에 \(next.name)"))
        }
        parts.append(moment.spokenTime)
        return parts.joined(separator: ", ")
    }
}

/// The current animal walks along a track toward the next routine's icon.
struct JourneyBar: View {
    let progress: Double
    let animal: Zodiac
    let goalSymbol: String
    let track: Color

    var body: some View {
        GeometryReader { geo in
            let token: CGFloat = 36
            let travel = max(geo.size.width - token * 2 - 4, 0)
            let x = travel * CGFloat(progress)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(track)
                    .frame(height: 14)
                Capsule()
                    .fill(animal.color)
                    .frame(width: x + token / 2, height: 14)
                Image(animal.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: token, height: token)
                    .offset(x: x)
                Image(systemName: goalSymbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Color.ink)
                    .frame(width: token, height: token)
                    .background(Color.white, in: Circle())
                    .overlay(Circle().strokeBorder(Color.ink, lineWidth: 2))
                    .offset(x: geo.size.width - token)
            }
            .frame(height: token)
        }
        .frame(height: 36)
        .accessibilityHidden(true)
    }
}

#Preview {
    ContentView()
}
