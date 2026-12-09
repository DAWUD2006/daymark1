import EventKit
import SwiftUI

enum CalendarMode: String, CaseIterable, Identifiable {
    case month = "Month", week = "Week", day = "Day", agenda = "Agenda"
    var id: String { rawValue }

    var step: Calendar.Component {
        switch self {
        case .month, .agenda: return .month
        case .week: return .weekOfYear
        case .day: return .day
        }
    }
}

struct RootView: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL

    @AppStorage("mode") private var mode = CalendarMode.month
    @State private var selected = Calendar.current.startOfDay(for: .now)
    @State private var draft: EventDraft?
    @State private var showCalendars = false
    @State private var showSearch = false

    var body: some View {
        NavigationStack {
            Group {
                if store.accessDenied {
                    ContentUnavailableView {
                        Label("Calendar access is off", systemImage: "calendar.badge.exclamationmark")
                    } description: {
                        Text(store.errorMessage ?? "Allow full access in Settings to see and edit your events.")
                    } actions: {
                        Button("Try again") { Task { await store.requestAccess() } }
                        Button("Open Settings") {
                            if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                        }
                    }
                } else {
                    content
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    Button("Calendars", systemImage: "line.3.horizontal") { showCalendars = true }
                    Button("Today") { selected = Calendar.current.startOfDay(for: .now) }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Search", systemImage: "magnifyingglass") { showSearch = true }
                    Button("New event", systemImage: "plus") { newEvent(at: defaultStart) }
                        .disabled(!store.hasAccess)
                }
            }
            .safeAreaInset(edge: .bottom) { bottomBar }
        }
        .task { await store.requestAccess() }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged).receive(on: RunLoop.main)) { _ in
            store.reload()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { store.reload() }
        }
        .sheet(item: $draft) { EditorView(draft: $0) }
        .sheet(isPresented: $showCalendars) { CalendarsView() }
        .sheet(isPresented: $showSearch) { SearchView() }
        .alert("Something went wrong", isPresented: Binding(
            get: { store.errorMessage != nil && draft == nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK") {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    @ViewBuilder private var content: some View {
        switch mode {
        case .month:
            MonthView(selected: $selected, onOpen: edit, onSwipe: move)
        case .week:
            HoursGrid(days: DateGrid.days(from: DateGrid.startOfWeek(selected), count: 7),
                      onOpen: edit, onCreate: newEvent, onSwipe: move)
        case .day:
            HoursGrid(days: [selected], onOpen: edit, onCreate: newEvent, onSwipe: move)
        case .agenda:
            AgendaView(from: selected, onOpen: edit)
        }
    }

    private var bottomBar: some View {
        HStack {
            Button("Previous", systemImage: "chevron.left") { move(-1) }
            Picker("View", selection: $mode) {
                ForEach(CalendarMode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            Button("Next", systemImage: "chevron.right") { move(1) }
        }
        .labelStyle(.iconOnly)
        .padding()
        .background(.bar)
    }

    private var title: String {
        switch mode {
        case .day: return selected.formatted(.dateTime.weekday(.abbreviated).day().month())
        default: return selected.formatted(.dateTime.month(.abbreviated).year())
        }
    }

    private var defaultStart: Date {
        let hour = Calendar.current.component(.hour, from: .now)
        return Calendar.current.date(bySettingHour: min(hour + 1, 23), minute: 0, second: 0, of: selected) ?? selected
    }

    private func move(_ direction: Int) {
        selected = Calendar.current.date(byAdding: mode.step, value: direction, to: selected) ?? selected
    }

    private func newEvent(at date: Date) {
        guard store.hasAccess else { return }
        var new = EventDraft(start: date)
        new.calendarID = store.defaultCalendarID
        draft = new
    }

    private func edit(_ occurrence: Occurrence) {
        draft = EventDraft(event: occurrence.event)
    }
}
