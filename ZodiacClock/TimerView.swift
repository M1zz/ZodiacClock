import SwiftUI

/// A single countdown. Stored as an end date so it keeps running while the app is closed.
final class TimerStore: ObservableObject {
    @Published private(set) var endDate: Date?

    private let key = "timer.end"

    init() {
        let saved = UserDefaults.standard.double(forKey: key)
        // Forget a timer that finished a while ago.
        if saved > 0, Date().timeIntervalSince1970 - saved < 600 {
            endDate = Date(timeIntervalSince1970: saved)
        }
    }

    func start(minutes: Int) {
        let end = Date().addingTimeInterval(Double(minutes) * 60)
        endDate = end
        UserDefaults.standard.set(end.timeIntervalSince1970, forKey: key)
        Reminders.scheduleTimer(at: end)
    }

    func stop() {
        endDate = nil
        UserDefaults.standard.removeObject(forKey: key)
        Reminders.cancelTimer()
    }

    func isRunning(at now: Date) -> Bool {
        guard let endDate else { return false }
        return now < endDate
    }

    func isFinished(at now: Date) -> Bool {
        guard let endDate else { return false }
        return now >= endDate
    }

    func secondsLeft(at now: Date) -> Double {
        guard let endDate else { return 0 }
        return max(endDate.timeIntervalSince(now), 0)
    }

    /// Whole minutes left, rounded up so the last minute reads as 1.
    func minutesLeft(at now: Date) -> Int {
        Int((secondsLeft(at: now) / 60).rounded(.up))
    }
}

/// Visual timer: the time that is left is a colored wedge of an hour, and it shrinks.
struct TimerView: View {
    @ObservedObject var timer: TimerStore
    @Environment(\.dismiss) private var dismiss

    private static let presets = [5, 10, 15, 20, 30, 45, 60]

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let now = context.date
                Group {
                    if timer.isFinished(at: now) {
                        finished
                    } else if timer.isRunning(at: now) {
                        running(now: now)
                    } else {
                        picker
                    }
                }
                .sensoryFeedback(.success, trigger: timer.isFinished(at: now))
            }
            .navigationTitle("타이머")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") {
                        dismiss()
                    }
                }
            }
        }
    }

    private var picker: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("얼마나 할까요?")
                    .font(.title2.bold())

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 14)], spacing: 14) {
                    ForEach(Self.presets, id: \.self) { minutes in
                        Button {
                            timer.start(minutes: minutes)
                        } label: {
                            VStack(spacing: 8) {
                                TimerDisk(fraction: Double(minutes) / 60, lineWidth: 2)
                                    .frame(width: 64, height: 64)
                                Text("\(minutes)분")
                                    .font(.title3.bold())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(20)
        }
    }

    private func running(now: Date) -> some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)

            TimerDisk(fraction: timer.secondsLeft(at: now) / 3600, lineWidth: 5)
                .animation(.linear(duration: 1), value: timer.secondsLeft(at: now))
                .frame(maxWidth: 320, maxHeight: 320)
                .accessibilityHidden(true)

            Text("\(timer.minutesLeft(at: now))분 남음")
                .font(.largeTitle.bold())
                .monospacedDigit()

            Spacer(minLength: 0)

            Button {
                timer.stop()
            } label: {
                Text("그만하기")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.bordered)
        }
        .padding(24)
    }

    private var finished: some View {
        VStack(spacing: 24) {
            Spacer(minLength: 0)

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 120))
                .foregroundStyle(Color.timerWedge)
                .accessibilityHidden(true)

            Text("시간이 다 됐어요")
                .font(.largeTitle.bold())

            Spacer(minLength: 0)

            Button {
                timer.stop()
                dismiss()
            } label: {
                Text("확인")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(24)
    }
}

/// One hour as a full circle; `fraction` of it is filled, starting at the top and going clockwise.
struct TimerDisk: View {
    let fraction: Double
    let lineWidth: CGFloat

    var body: some View {
        ZStack {
            Circle()
                .fill(Color(.systemBackground))
            Wedge(fraction: fraction)
                .fill(Color.timerWedge)
            Circle()
                .strokeBorder(Color.primary, lineWidth: lineWidth)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

struct Wedge: Shape {
    var fraction: Double

    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        let amount = min(max(fraction, 0), 1)
        guard amount > 0 else { return path }
        if amount >= 1 {
            path.addEllipse(in: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
            return path
        }
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: .degrees(-90), endAngle: .degrees(-90 + 360 * amount), clockwise: false)
        path.closeSubpath()
        return path
    }
}

extension Color {
    static let timerWedge = Color(hex: 0xD1553F)
}

#Preview {
    TimerView(timer: TimerStore())
}
