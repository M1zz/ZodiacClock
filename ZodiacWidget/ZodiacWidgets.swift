import SwiftUI
import WidgetKit

struct ClockEntry: TimelineEntry {
    let date: Date
    let routines: [Routine]

    var moment: ZodiacMoment { ZodiacMoment(date: date) }
    var day: DayState { DayState(routines: routines, date: moment.date) }
}

struct ClockProvider: TimelineProvider {
    func placeholder(in context: Context) -> ClockEntry {
        ClockEntry(date: .now, routines: Routine.defaults)
    }

    func getSnapshot(in context: Context, completion: @escaping (ClockEntry) -> Void) {
        completion(ClockEntry(date: .now, routines: RoutineStorage.load()))
    }

    /// Twelve hours ahead: a step every ten minutes for the hand, plus the moments a routine changes the
    /// picture: every five minutes of the hour before it, its start, and an hour later when it stops being "now".
    func getTimeline(in context: Context, completion: @escaping (Timeline<ClockEntry>) -> Void) {
        let routines = RoutineStorage.load()
        let calendar = Calendar.current
        let now = Date()
        let end = now.addingTimeInterval(12 * 3600)

        var dates: [Date] = [now]
        let hourStart = calendar.dateInterval(of: .hour, for: now)?.start ?? now
        var step = hourStart
        while step < end {
            if step > now { dates.append(step) }
            step = step.addingTimeInterval(600)
        }
        for routine in routines {
            for offset in Array(stride(from: -60, through: 0, by: 5)) + [DayState.nowMinutes] {
                let minutes = (routine.minutes + offset + 1440) % 1440
                let when = DateComponents(hour: minutes / 60, minute: minutes % 60)
                if let date = calendar.nextDate(after: now, matching: when, matchingPolicy: .nextTime), date < end {
                    dates.append(date)
                }
            }
        }

        let entries = Set(dates).sorted().map { ClockEntry(date: $0, routines: routines) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

struct ZodiacClockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "ZodiacClock", provider: ClockProvider()) { entry in
            ClockWidgetView(entry: entry)
        }
        .configurationDisplayName("십이지 시계")
        .description("지금이 어느 동물의 시간인지, 다음 일과가 무엇인지 보여 줍니다.")
        .supportedFamilies(Self.families)
    }

    private static var families: [WidgetFamily] {
        #if os(watchOS)
        [.accessoryCircular, .accessoryRectangular, .accessoryInline, .accessoryCorner]
        #else
        [.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline]
        #endif
    }
}

@main
struct ZodiacWidgetBundle: WidgetBundle {
    var body: some Widget {
        ZodiacClockWidget()
    }
}

struct ClockWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ClockEntry

    private var moment: ZodiacMoment { entry.moment }
    private var day: DayState { entry.day }

    /// Dark surroundings when the sun is down or it is sleep time, same as the app.
    private var isDark: Bool { day.isSleeping || !moment.isDaytime }
    private var ground: Color { day.isSleeping ? .sleepGround : (moment.isDaytime ? .white : .nightGround) }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                glance.padding(5)
            }
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            HStack(spacing: 8) {
                glance.frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 0) {
                    Text(nowText)
                        .font(.headline)
                    if let nextText {
                        Text(nextText)
                            .font(.body)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
            }
            .containerBackground(.clear, for: .widget)
        case .accessoryInline:
            Label {
                Text(verbatim: inlineText)
            } icon: {
                Image(systemName: isSoon ? day.next?.symbol ?? "clock" : day.current?.symbol ?? "clock")
            }
            .containerBackground(.clear, for: .widget)
        #if os(watchOS)
        case .accessoryCorner:
            glance
                .padding(3)
                .widgetLabel {
                    Text(nowText)
                }
                .containerBackground(.clear, for: .widget)
        #else
        case .systemMedium:
            HStack(spacing: 14) {
                dial
                VStack(alignment: .leading, spacing: 4) {
                    if let current = day.current {
                        Image(systemName: current.symbol)
                            .font(.title2.bold())
                    }
                    Text(nowText)
                        .font(.title3.bold())
                    Text(moment.title)
                        .font(.body)
                        .opacity(0.7)
                    Spacer(minLength: 0)
                    if let nextText {
                        Text(nextText)
                            .font(.body)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(isDark ? Color.white : Color.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .containerBackground(ground, for: .widget)
        #endif
        default:
            dial
                .containerBackground(ground, for: .widget)
        }
    }

    private var nowText: String {
        if day.isSleeping { return String(localized: "자는 시간") }
        return day.current?.name ?? moment.title
    }

    private var isSoon: Bool { day.lastHourMinutes != nil }

    private var nextText: String? {
        guard let next = day.next else { return nil }
        return isSoon ? String(localized: "곧: \(next.name)") : String(localized: "다음: \(next.name)")
    }

    private var inlineText: String {
        if isSoon, let nextText { return nextText }
        return day.current == nil ? moment.title : "\(moment.title) · \(nowText)"
    }

    /// The smallest widgets have room for one picture: the time left when it is running out, else the animal.
    @ViewBuilder
    private var glance: some View {
        if let minutes = day.lastHourMinutes, let next = day.next {
            Wedge(fraction: Double(minutes) / 60)
                .padding(4)
                .overlay(Circle().strokeBorder(lineWidth: 2))
                .widgetAccentable()
                .accessibilityElement()
                .accessibilityLabel("\(next.name)까지 \(minutes)분 남음")
        } else {
            animal
        }
    }

    private var animal: some View {
        Image(moment.current.imageName)
            .resizable()
            .scaledToFit()
            .widgetAccentable()
            .accessibilityLabel(moment.title)
    }

    private var dial: some View {
        DialView(
            moment: moment,
            nextMinutes: day.next?.minutes,
            nextSymbol: day.next?.symbol,
            minutesLeft: day.lastHourMinutes,
            ink: isDark ? Color(hex: 0xEEF0F4) : .ink,
            onInk: isDark ? .ink : .white
        )
        .accessibilityHidden(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(moment.title), \(nowText)")
    }
}
