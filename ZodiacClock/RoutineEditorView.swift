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
        VStack(alignment: .leading, spacing: 10) {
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

            HStack(spacing: 8) {
                Image(routine.zodiac.imageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 28)
                    .padding(4)
                    .background(routine.zodiac.color, in: Circle())
                Text("시계에는 ‘\(routine.zodiac.animal) 시간’으로 보여요")
                    .foregroundStyle(.secondary)
            }

            Toggle("잠자는 시간", isOn: $routine.isSleep)
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    RoutineEditorView(store: RoutineStore())
}
