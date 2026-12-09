import SwiftUI

struct MonthView: View {
    @Environment(CalendarStore.self) private var store
    @Binding var selected: Date
    let onOpen: (Occurrence) -> Void
    let onSwipe: (Int) -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)

    var body: some View {
        let days = DateGrid.monthDays(selected)
        let end = Calendar.current.date(byAdding: .day, value: 1, to: days[41]) ?? days[41]
        let events = store.occurrences(from: days[0], to: end)

        VStack(spacing: 4) {
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(days.prefix(7), id: \.self) { day in
                    Text(day.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.caption2.bold())
                        .foregroundStyle(.secondary)
                }
                ForEach(days, id: \.self) { day in
                    cell(day, events: events.filter { DateGrid.overlaps(start: $0.start, end: $0.end, day: day) })
                }
            }
            .padding(.horizontal, 6)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 40).onEnded { value in
                if abs(value.translation.width) > abs(value.translation.height) {
                    onSwipe(value.translation.width < 0 ? 1 : -1)
                }
            })

            List {
                Section(selected.formatted(date: .complete, time: .omitted)) {
                    let today = events.filter { DateGrid.overlaps(start: $0.start, end: $0.end, day: selected) }
                    if today.isEmpty {
                        Text("No events").foregroundStyle(.secondary)
                    }
                    ForEach(today) { item in
                        Button { onOpen(item) } label: { EventRow(item: item) }
                    }
                }
            }
            .listStyle(.plain)
        }
    }

    private func cell(_ day: Date, events: [Occurrence]) -> some View {
        let calendar = Calendar.current
        let isSelected = calendar.isDate(day, inSameDayAs: selected)
        let inMonth = calendar.isDate(day, equalTo: selected, toGranularity: .month)

        return Button {
            selected = day
        } label: {
            VStack(spacing: 1) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.footnote.weight(calendar.isDateInToday(day) ? .heavy : .regular))
                    .foregroundStyle(calendar.isDateInToday(day) ? Color.accentColor : Color.primary)
                ForEach(events.prefix(3)) { item in
                    Text(item.title)
                        .font(.system(size: 9))
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 2)
                        .background(item.color.opacity(0.28), in: RoundedRectangle(cornerRadius: 3))
                }
                if events.count > 3 {
                    Text("+\(events.count - 3)").font(.system(size: 8)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .frame(height: 58)
            .frame(maxWidth: .infinity)
            .clipped()
            .background(isSelected ? Color.accentColor.opacity(0.14) : Color.clear,
                        in: RoundedRectangle(cornerRadius: 8))
            .opacity(inMonth ? 1 : 0.35)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(day.formatted(date: .long, time: .omitted)), \(events.count) events")
    }
}

struct EventRow: View {
    let item: Occurrence

    var body: some View {
        HStack(spacing: 10) {
            Capsule().fill(item.color).frame(width: 4)
            VStack(alignment: .leading) {
                Text(item.title).foregroundStyle(.primary)
                Text(item.isAllDay ? "All day" :
                        "\(item.start.formatted(date: .omitted, time: .shortened)) – \(item.end.formatted(date: .omitted, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
