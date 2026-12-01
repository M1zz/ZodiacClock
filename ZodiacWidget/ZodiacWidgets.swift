import SwiftUI
import WidgetKit

struct ClockEntry: TimelineEntry {
    let date: Date
    let routines: [Routine]

    var moment: ZodiacMoment { ZodiacMoment(date: date) }
    var day: DayState { DayState(routines: routines, minutes: moment.minutesOfDay) }
}

struct ClockProvider: TimelineProvider {
    func placeholder(in context: Context) -> ClockEntry {
        ClockEntry(date: .now, routines: Routine.defaults)
    }

    func getSnapshot(in context: Context, completion: @escaping (ClockEntry) -> Void) {
        completion(ClockEntry(date: .now, routines: RoutineStorage.load()))
    }

    /// Twelve hours ahead: a step every ten minutes for the hand, plus the exact start of each routine.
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
            var when = DateComponents()
            when.hour = routine.minutes / 60
            when.minute = routine.minutes % 60
            if let start = calendar.nextDate(after: now, matching: when, matchingPolicy: .nextTime), start < end {
                dates.append(start)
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
                animal.padding(5)
            }
            .containerBackground(.clear, for: .widget)
        case .accessoryRectangular:
            HStack(spacing: 8) {
                animal.frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 0) {
                    Text(nowText)
                        .font(.headline)
                    if let next = day.next {
                        Text("다음: \(next.name)")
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
                Text(verbatim: "\(moment.title) · \(nowText)")
            } icon: {
                Image(systemName: day.current?.symbol ?? "clock")
            }
            .containerBackground(.clear, for: .widget)
        #if os(watchOS)
        case .accessoryCorner:
            animal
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
                    if let next = day.next {
                        Text("다음: \(next.name)")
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
            ink: isDark ? Color(hex: 0xEEF0F4) : .ink,
            onInk: isDark ? .ink : .white
        )
        .accessibilityHidden(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(moment.title), \(nowText)")
    }
}
