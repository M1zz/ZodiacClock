import SwiftUI

/// What the standing screen shows large. One thing at a time: whatever is running out comes first.
enum StandFace: Equatable {
    case timerDone
    case timer
    case lastHour(minutes: Int)
    case dial

    /// "Time's up" stays for a minute, then the clock comes back by itself.
    init(day: DayState, timer: TimerStore, now: Date) {
        if timer.isRunning(at: now) {
            self = .timer
        } else if timer.isFinished(at: now), let end = timer.endDate, now.timeIntervalSince(end) < 60 {
            self = .timerDone
        } else if let minutes = day.lastHourMinutes {
            self = .lastHour(minutes: minutes)
        } else {
            self = .dial
        }
    }
}

/// Full screen clock for a phone or iPad standing on a desk or shelf. The screen stays on, in portrait or landscape.
struct StandView: View {
    @ObservedObject var store: RoutineStore
    @ObservedObject var timer: TimerStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let moment = ZodiacMoment(date: context.date)
            let day = store.state(at: moment.date)
            let onDark = day.isSleeping || !moment.isDaytime
            let ground: Color = day.isSleeping ? .sleepGround : (moment.isDaytime ? .ground : .nightGround)

            ZStack {
                ground
                    .ignoresSafeArea()
                    .animation(.easeInOut(duration: 1.5), value: ground)

                GeometryReader { geo in
                    let wide = geo.size.width > geo.size.height
                    let layout = wide ? AnyLayout(HStackLayout(spacing: 32)) : AnyLayout(VStackLayout(spacing: 24))
                    let face = StandFace(day: day, timer: timer, now: context.date)

                    layout {
                        picture(face, moment: moment, day: day, now: context.date, onDark: onDark)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        words(face, moment: moment, day: day, now: context.date, size: min(geo.size.width, geo.size.height) * 0.12)
                            .frame(maxWidth: wide ? geo.size.width * 0.42 : .infinity)
                            .padding(.bottom, wide ? 0 : 32)
                    }
                    // Drift a little so the same pixels are not lit all day.
                    .offset(x: CGFloat(moment.minute % 5) * 2 - 4)
                }
                .padding(24)
                .foregroundStyle(onDark ? Color.white : Color.ink)
                .compositingGroup()
                .opacity(day.isSleeping ? 0.6 : 1)
                .accessibilityElement(children: .combine)
            }
            .overlay(alignment: .topTrailing) {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.title3.bold())
                        .foregroundStyle(onDark ? Color.white : Color.ink)
                        .frame(width: 52, height: 52)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .opacity(0.5)
                .padding(8)
                .accessibilityLabel("닫기")
            }
            .environment(\.colorScheme, onDark ? .dark : .light)
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .keepsScreenOn()
        .onAppear { Orientation.allowLandscape(true) }
        .onDisappear { Orientation.allowLandscape(false) }
    }

    @ViewBuilder
    private func picture(_ face: StandFace, moment: ZodiacMoment, day: DayState, now: Date, onDark: Bool) -> some View {
        switch face {
        case .timerDone:
            Image(systemName: "checkmark.circle.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color.timerWedge)
                .accessibilityHidden(true)
        case .timer:
            TimerDisk(fraction: timer.secondsLeft(at: now) / 3600, lineWidth: 6)
                .animation(.linear(duration: 1), value: timer.secondsLeft(at: now))
        case .lastHour(let minutes):
            TimerDisk(fraction: Double(minutes) / 60, lineWidth: 6)
                .animation(.linear(duration: 1), value: minutes)
        case .dial:
            DialView(
                moment: moment,
                nextMinutes: day.next?.minutes,
                nextSymbol: day.next?.symbol,
                ink: onDark ? Color(hex: 0xEEF0F4) : .ink,
                onInk: onDark ? .ink : .white
            )
        }
    }

    @ViewBuilder
    private func words(_ face: StandFace, moment: ZodiacMoment, day: DayState, now: Date, size: CGFloat) -> some View {
        switch face {
        case .timerDone:
            Text("시간이 다 됐어요").bigLine(size)
        case .timer:
            Text("\(timer.minutesLeft(at: now))분 남음").bigLine(size)
        case .lastHour, .dial:
            DayWords(moment: moment, day: day, size: size)
        }
    }
}

/// The words under or beside the clock: one thing in big letters, and what comes after it.
struct DayWords: View {
    let moment: ZodiacMoment
    let day: DayState
    var showsTime = false
    var size: CGFloat = 34

    private var label: Font { .system(size: max(20, size * 0.5), weight: .bold) }
    private var isSoon: Bool { day.lastHourMinutes != nil }
    private var nextLabel: LocalizedStringKey { isSoon ? "곧" : "다음" }

    var body: some View {
        VStack(spacing: size * 0.4) {
            VStack(spacing: 4) {
                if let current = day.current {
                    if !day.isSleeping {
                        Text("지금")
                            .font(label)
                            .opacity(0.7)
                    }
                    headline(day.isSleeping ? String(localized: "자는 시간") : current.name, symbol: current.symbol)
                } else if let next = day.next {
                    if isSoon {
                        Text(nextLabel)
                            .font(label)
                            .modifier(SoonBadge())
                    } else {
                        Text(nextLabel)
                            .font(label)
                            .opacity(0.7)
                    }
                    headline(next.name, symbol: next.symbol)
                } else {
                    headline(moment.title, symbol: nil)
                }
                Text(showsTime ? moment.subtitle : moment.title)
                    .font(.system(size: max(17, size * 0.4), weight: .medium))
                    .opacity(0.7)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            // What comes after the current routine. In its last hour it wears the color of the wedge.
            if day.current != nil, let next = day.next {
                if isSoon {
                    nextLine(next).modifier(SoonBadge())
                } else {
                    nextLine(next)
                }
            }
        }
    }

    private func nextLine(_ next: Routine) -> some View {
        HStack(spacing: 8) {
            Text(nextLabel)
                .opacity(isSoon ? 1 : 0.7)
            Image(systemName: next.symbol)
            Text(next.name)
            if showsTime {
                Text(next.timeText)
                    .monospacedDigit()
            }
        }
        .font(label)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func headline(_ text: String, symbol: String?) -> some View {
        HStack(spacing: size * 0.3) {
            if let symbol {
                Image(systemName: symbol)
            }
            Text(text)
        }
        .bigLine(size)
    }
}

/// Same red as the wedge, so the shrinking shape and the routine it belongs to read as one.
private struct SoonBadge: ViewModifier {
    func body(content: Content) -> some View {
        content
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Color.timerWedge, in: Capsule())
    }
}

private extension View {
    func bigLine(_ size: CGFloat) -> some View {
        font(.system(size: size, weight: .black))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}
