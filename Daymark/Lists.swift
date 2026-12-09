import EventKit
import SwiftUI

struct AgendaView: View {
    @Environment(CalendarStore.self) private var store
    let from: Date
    let onOpen: (Occurrence) -> Void

    var body: some View {
        let end = Calendar.current.date(byAdding: .day, value: 90, to: from) ?? from
        EventList(items: store.occurrences(from: from, to: end), notBefore: from,
                  empty: "Nothing in the next 90 days", onOpen: onOpen)
    }
}

/// Events grouped by day.
struct EventList: View {
    let items: [Occurrence]
    var notBefore = Date.distantPast
    let empty: String
    let onOpen: (Occurrence) -> Void

    var body: some View {
        let groups = Dictionary(grouping: items) { Calendar.current.startOfDay(for: max($0.start, notBefore)) }
        if items.isEmpty {
            ContentUnavailableView(empty, systemImage: "calendar")
        } else {
            List {
                ForEach(groups.keys.sorted(), id: \.self) { day in
                    Section(day.formatted(date: .complete, time: .omitted)) {
                        ForEach(groups[day] ?? []) { item in
                            Button { onOpen(item) } label: { EventRow(item: item) }
                        }
                    }
                }
            }
        }
    }
}

struct SearchView: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var all: [Occurrence] = []
    @State private var draft: EventDraft?

    var body: some View {
        let text = query.trimmingCharacters(in: .whitespaces)
        let matches = text.isEmpty ? [] : all.filter { item in
            [item.title, item.event.location ?? "", item.event.notes ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(text) }
        }
        NavigationStack {
            EventList(items: matches, empty: text.isEmpty ? "Search one year back and ahead" : "No matches") {
                draft = EventDraft(event: $0.event)
            }
            .navigationTitle("Search")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always))
            .toolbar { Button("Done") { dismiss() } }
        }
        .task(id: store.revision) {
            let calendar = Calendar.current
            let start = calendar.date(byAdding: .year, value: -1, to: .now) ?? .now
            let end = calendar.date(byAdding: .year, value: 1, to: .now) ?? .now
            all = store.occurrences(from: start, to: end)
        }
        .sheet(item: $draft) { EditorView(draft: $0) }
    }
}

struct CalendarsView: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List(store.calendars, id: \.calendarIdentifier) { calendar in
                Toggle(isOn: Binding(
                    get: { !store.hiddenIDs.contains(calendar.calendarIdentifier) },
                    set: { visible in
                        if visible {
                            store.hiddenIDs.remove(calendar.calendarIdentifier)
                        } else {
                            store.hiddenIDs.insert(calendar.calendarIdentifier)
                        }
                    }
                )) {
                    Label {
                        VStack(alignment: .leading) {
                            Text(calendar.title)
                            Text(calendar.source?.title ?? "").font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: {
                        Image(systemName: "circle.fill").foregroundStyle(Color(cgColor: calendar.cgColor))
                    }
                }
            }
            .navigationTitle("Calendars")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
