import EventKit
import Observation
import SwiftUI

/// One occurrence of an event. Recurring events share an identifier, so the start date is part of the id.
struct Occurrence: Identifiable {
    let event: EKEvent
    var id: String { "\(event.eventIdentifier ?? event.calendarItemIdentifier)-\(start.timeIntervalSince1970)" }
    var title: String { event.title?.isEmpty == false ? event.title : "(No title)" }
    var start: Date { event.startDate }
    var end: Date { event.endDate }
    var isAllDay: Bool { event.isAllDay }
    var color: Color { event.calendar.map { Color(cgColor: $0.cgColor) } ?? .accentColor }
}

enum RepeatChoice: String, CaseIterable, Identifiable {
    case never = "Never", daily = "Daily", weekly = "Weekly", monthly = "Monthly", yearly = "Yearly"
    case custom = "Custom"
    var id: String { rawValue }

    init(_ rules: [EKRecurrenceRule]?) {
        guard let rule = rules?.first else { self = .never; return }
        let isSimple = rule.interval == 1 && rule.recurrenceEnd == nil
        switch rule.frequency {
        case .daily where isSimple: self = .daily
        case .weekly where isSimple && (rule.daysOfTheWeek?.count ?? 0) <= 1: self = .weekly
        case .monthly where isSimple: self = .monthly
        case .yearly where isSimple: self = .yearly
        default: self = .custom
        }
    }

    var rule: EKRecurrenceRule? {
        let frequency: EKRecurrenceFrequency
        switch self {
        case .daily: frequency = .daily
        case .weekly: frequency = .weekly
        case .monthly: frequency = .monthly
        case .yearly: frequency = .yearly
        case .never, .custom: return nil
        }
        return EKRecurrenceRule(recurrenceWith: frequency, interval: 1, end: nil)
    }
}

/// Editable copy of an event, so cancelling never touches the original.
struct EventDraft: Identifiable {
    let id = UUID()
    var event: EKEvent?
    var title = ""
    var location = ""
    var notes = ""
    var isAllDay = false
    var start: Date
    var end: Date
    var calendarID = ""
    var repeats = RepeatChoice.never
    /// Minutes before the start. nil means no reminder, -1 means keep the existing alarms.
    var reminder: Int?

    init(start: Date) {
        self.start = start
        self.end = start.addingTimeInterval(3600)
    }

    init(event: EKEvent) {
        self.event = event
        title = event.title ?? ""
        location = event.location ?? ""
        notes = event.notes ?? ""
        isAllDay = event.isAllDay
        start = event.startDate
        end = event.endDate
        calendarID = event.calendar?.calendarIdentifier ?? ""
        repeats = RepeatChoice(event.recurrenceRules)
        if let alarms = event.alarms, !alarms.isEmpty {
            let offset = alarms[0].relativeOffset
            let isSimple = alarms.count == 1 && alarms[0].absoluteDate == nil && offset <= 0
            let minutes = isSimple ? Int(-offset / 60) : -1
            reminder = EventDraft.reminderOptions.contains(minutes) ? minutes : -1
        }
    }

    static let reminderOptions = [0, 5, 15, 30, 60, 1440]
}

@MainActor
@Observable
final class CalendarStore {
    private let eventStore = EKEventStore()
    private(set) var hasAccess = false
    private(set) var accessDenied = false
    private(set) var revision = 0
    var errorMessage: String?
    var hiddenIDs = Set(UserDefaults.standard.stringArray(forKey: "hiddenCalendars") ?? []) {
        didSet { UserDefaults.standard.set(Array(hiddenIDs), forKey: "hiddenCalendars") }
    }

    var calendars: [EKCalendar] {
        _ = revision
        guard hasAccess else { return [] }
        return eventStore.calendars(for: .event).sorted { $0.title < $1.title }
    }

    var writableCalendars: [EKCalendar] { calendars.filter(\.allowsContentModifications) }

    var defaultCalendarID: String {
        eventStore.defaultCalendarForNewEvents?.calendarIdentifier
            ?? writableCalendars.first?.calendarIdentifier ?? ""
    }

    func requestAccess() async {
        do {
            hasAccess = try await eventStore.requestFullAccessToEvents()
        } catch {
            errorMessage = error.localizedDescription
        }
        accessDenied = !hasAccess
        revision += 1
    }

    /// Called when the system calendar database changes (iCloud sync, other apps).
    func reload() {
        hasAccess = EKEventStore.authorizationStatus(for: .event) == .fullAccess
        if hasAccess { accessDenied = false }
        revision += 1
    }

    func occurrences(from start: Date, to end: Date) -> [Occurrence] {
        _ = revision
        let visible = calendars.filter { !hiddenIDs.contains($0.calendarIdentifier) }
        // An empty array would mean "all calendars" to EventKit.
        guard hasAccess, !visible.isEmpty else { return [] }
        let predicate = eventStore.predicateForEvents(withStart: start, end: end, calendars: visible)
        return eventStore.events(matching: predicate)
            .map { Occurrence(event: $0) }
            .sorted { ($0.isAllDay ? 0 : 1, $0.start) < ($1.isAllDay ? 0 : 1, $1.start) }
    }

    func save(_ draft: EventDraft, span: EKSpan) -> Bool {
        let event = draft.event ?? EKEvent(eventStore: eventStore)
        let oldRepeat = RepeatChoice(event.recurrenceRules)
        event.title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines)
        event.location = draft.location
        event.notes = draft.notes
        event.isAllDay = draft.isAllDay
        event.startDate = draft.start
        event.endDate = draft.end
        if let calendar = eventStore.calendar(withIdentifier: draft.calendarID) {
            event.calendar = calendar
        }
        if draft.repeats != oldRepeat && draft.repeats != .custom {
            event.recurrenceRules = draft.repeats.rule.map { [$0] }
        }
        if draft.reminder != -1 {
            event.alarms = draft.reminder.map { [EKAlarm(relativeOffset: TimeInterval(-$0 * 60))] }
        }
        do {
            try eventStore.save(event, span: span, commit: true)
            revision += 1
            return true
        } catch {
            event.reset()
            errorMessage = error.localizedDescription
            return false
        }
    }

    func delete(_ event: EKEvent, span: EKSpan) -> Bool {
        do {
            try eventStore.remove(event, span: span, commit: true)
            revision += 1
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }
}
