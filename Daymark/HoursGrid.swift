import SwiftUI

/// Hour-by-hour layout used by both the day and week views.
struct HoursGrid: View {
    @Environment(CalendarStore.self) private var store
    let days: [Date]
    let onOpen: (Occurrence) -> Void
    let onCreate: (Date) -> Void
    let onSwipe: (Int) -> Void

    private let hourHeight: CGFloat = 52
    private let gutter: CGFloat = 40

    var body: some View {
        let first = days.first ?? .now
        let end = Calendar.current.date(byAdding: .day, value: 1, to: days.last ?? first) ?? first
        let events = store.occurrences(from: first, to: end)

        VStack(spacing: 0) {
            header(events)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    HStack(alignment: .top, spacing: 0) {
                        VStack(spacing: 0) {
                            ForEach(0..<24, id: \.self) { hour in
                                Text(String(format: "%02d", hour))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .frame(width: gutter, height: hourHeight, alignment: .top)
                                    .id(hour)
                            }
                        }
                        ForEach(days, id: \.self) { day in
                            column(day, events: events)
                        }
                    }
                    .padding(.top, 4)
                }
                .onAppear { proxy.scrollTo(7, anchor: .top) }
            }
        }
        .simultaneousGesture(DragGesture(minimumDistance: 60).onEnded { value in
            if abs(value.translation.width) > 2 * abs(value.translation.height) {
                onSwipe(value.translation.width < 0 ? 1 : -1)
            }
        })
    }

    private func header(_ events: [Occurrence]) -> some View {
        HStack(alignment: .top, spacing: 0) {
            Color.clear.frame(width: gutter, height: 1)
            ForEach(days, id: \.self) { day in
                VStack(spacing: 2) {
                    Text(day.formatted(.dateTime.weekday(.abbreviated).day()))
                        .font(.caption.bold())
                        .foregroundStyle(Calendar.current.isDateInToday(day) ? Color.accentColor : Color.primary)
                    let allDay = events.filter { $0.isAllDay && DateGrid.overlaps(start: $0.start, end: $0.end, day: day) }
                    ForEach(allDay.prefix(3)) { item in
                        Button { onOpen(item) } label: { chip(item).frame(height: 16) }
                            .buttonStyle(.plain)
                    }
                    if allDay.count > 3 {
                        Text("+\(allDay.count - 3)").font(.caption2)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
    }

    private func chip(_ item: Occurrence) -> some View {
        Text(item.title)
            .font(.caption2)
            .padding(2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(item.color.opacity(0.3), in: RoundedRectangle(cornerRadius: 4))
            .clipped()
    }

    private func column(_ day: Date, events: [Occurrence]) -> some View {
        let timed = events
            .filter { !$0.isAllDay && DateGrid.overlaps(start: $0.start, end: $0.end, day: day) }
            .sorted { $0.start < $1.start }
        let spans = timed.map { item -> (start: Double, end: Double) in
            let start = hours(item.start, on: day)
            return (start, max(hours(item.end, on: day), start + 0.5))
        }
        let slots = DateGrid.columns(spans)

        return GeometryReader { geometry in
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    ForEach(0..<24, id: \.self) { hour in
                        Rectangle()
                            .fill(Color.clear)
                            .frame(height: hourHeight)
                            .overlay(alignment: .top) { Divider() }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                if let date = Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: day) {
                                    onCreate(date)
                                }
                            }
                    }
                }
                ForEach(Array(timed.enumerated()), id: \.element.id) { index, item in
                    let width = geometry.size.width / CGFloat(slots[index].of)
                    Button { onOpen(item) } label: { chip(item) }
                        .buttonStyle(.plain)
                        .frame(width: max(width - 1, 1),
                               height: CGFloat(spans[index].end - spans[index].start) * hourHeight - 1)
                        .offset(x: CGFloat(slots[index].column) * width,
                                y: CGFloat(spans[index].start) * hourHeight)
                }
                if Calendar.current.isDateInToday(day) {
                    Rectangle()
                        .fill(Color.red)
                        .frame(height: 1.5)
                        .offset(y: CGFloat(hours(.now, on: day)) * hourHeight)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(height: hourHeight * 24)
        .overlay(alignment: .leading) { Divider() }
    }

    /// Wall-clock position of `date` on `day`, clamped to 0...24 (stays correct across clock changes).
    private func hours(_ date: Date, on day: Date) -> Double {
        let calendar = Calendar.current
        if !calendar.isDate(date, inSameDayAs: day) {
            return date < day ? 0 : 24
        }
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
    }
}
