import LeeoKit
import SwiftUI

/// Editor for the day's routines. Numbers are fine here: this is where times get set once.
struct RoutineEditorView: View {
    @ObservedObject var store: RoutineStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Toggle("일과 시작할 때 알림", isOn: Binding(
                        get: { store.remindersOn },
                        set: { store.setReminders($0) }
                    ))
                } footer: {
                    Text("알림을 켜면 각 일과가 시작되는 시각에 알려 줍니다.")
                        .font(.body)
                }

                Section {
                    ForEach($store.routines) { $routine in
                        RoutineRow(routine: $routine)
                    }
                    .onDelete { offsets in
                        store.routines.remove(atOffsets: offsets)
                    }
                } footer: {
                    Text("‘남은 한 시간 보기’를 켠 일과는 시작 한 시간 전부터 남은 시간이 줄어드는 모습으로 보입니다. 알림을 켰다면 그때도 알려 줍니다.")
                        .font(.body)
                    Text("‘잠자는 시간’으로 표시한 일과가 시작되면 다음 일과까지 화면이 어두워집니다.")
                        .font(.body)
                }

                Section {
                    Button("일과 추가") {
                        store.add()
                    }
                    Button("기본 일과로 되돌리기", role: .destructive) {
                        store.reset()
                    }
                }

                Section("의견과 지원") {
                    NavigationLink(LeeoRoadmapText.entry) { LeeoRoadmapView<ClockSpec>() }
                    LeeoSupportSection<ClockSpec>()
                }
            }
            .navigationTitle("하루 일과")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("완료") {
                        dismiss()
                    }
                }
            }
            .onDisappear {
                store.commit()
            }
        }
    }
}

private struct RoutineRow: View {
    @Binding var routine: Routine

    private var time: Binding<Date> {
        Binding<Date>(
            get: {
                Calendar.current.date(
                    bySettingHour: routine.minutes / 60,
                    minute: routine.minutes % 60,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { newValue in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                routine.minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
            }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Picker("아이콘", selection: $routine.symbol) {
                    ForEach(Routine.symbols, id: \.self) { symbol in
                        Image(systemName: symbol).tag(symbol)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()

                TextField("일과 이름", text: $routine.name)
                    .font(.headline)
            }

            DatePicker("시간", selection: time, displayedComponents: .hourAndMinute)

            WeekdayPicker(weekdays: $routine.weekdays)

            Toggle("남은 한 시간 보기", isOn: $routine.hasCountdown)

            Toggle("잠자는 시간", isOn: $routine.isSleep)
        }
        .padding(.vertical, 4)
    }
}

/// Seven round toggles, one per weekday, in the order of the user's calendar. At least one stays on.
private struct WeekdayPicker: View {
    @Binding var weekdays: Set<Int>

    private var order: [Int] {
        let first = Calendar.current.firstWeekday
        return (0..<7).map { (first - 1 + $0) % 7 + 1 }
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(order, id: \.self) { day in
                let isOn = weekdays.contains(day)
                Button {
                    if !isOn {
                        weekdays.insert(day)
                    } else if weekdays.count > 1 {
                        weekdays.remove(day)
                    }
                } label: {
                    Text(Calendar.current.veryShortStandaloneWeekdaySymbols[day - 1])
                        .font(.body.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(isOn ? Color(.systemBackground) : Color.primary)
                        .frame(maxWidth: .infinity, minHeight: 40)
                        .background(isOn ? Color.primary : Color(.tertiarySystemFill), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Calendar.current.standaloneWeekdaySymbols[day - 1])
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

#Preview {
    RoutineEditorView(store: RoutineStore())
}
