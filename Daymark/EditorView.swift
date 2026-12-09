import EventKit
import SwiftUI

struct EditorView: View {
    @Environment(CalendarStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var draft: EventDraft
    @State private var askSaveSpan = false
    @State private var askDelete = false
    private let originalRepeat: RepeatChoice

    init(draft: EventDraft) {
        _draft = State(initialValue: draft)
        originalRepeat = draft.repeats
    }

    private var isRecurring: Bool { draft.event?.hasRecurrenceRules == true }
    private var readOnly: Bool { draft.event?.calendar?.allowsContentModifications == false }

    private var canSave: Bool {
        !readOnly && !draft.calendarID.isEmpty
            && !draft.title.trimmingCharacters(in: .whitespaces).isEmpty
            && draft.end >= draft.start
    }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        TextField("Title", text: $draft.title)
                        TextField("Location", text: $draft.location)
                    }
                    Section {
                        Toggle("All day", isOn: $draft.isAllDay)
                        DatePicker("Starts", selection: $draft.start, displayedComponents: components)
                        DatePicker("Ends", selection: $draft.end, in: draft.start..., displayedComponents: components)
                    }
                    Section {
                        Picker("Calendar", selection: $draft.calendarID) {
                            ForEach(readOnly ? store.calendars : store.writableCalendars, id: \.calendarIdentifier) {
                                Text($0.title).tag($0.calendarIdentifier)
                            }
                        }
                        Picker("Repeat", selection: $draft.repeats) {
                            ForEach(RepeatChoice.allCases.filter { $0 != .custom || originalRepeat == .custom }) {
                                Text($0.rawValue).tag($0)
                            }
                        }
                        Picker("Reminder", selection: $draft.reminder) {
                            Text("None").tag(Int?.none)
                            ForEach(EventDraft.reminderOptions, id: \.self) {
                                Text(label(minutes: $0)).tag(Int?.some($0))
                            }
                            if draft.reminder == -1 {
                                Text("Custom").tag(Int?.some(-1))
                            }
                        }
                    }
                    Section("Notes") {
                        TextEditor(text: $draft.notes).frame(minHeight: 90)
                    }
                }
                .disabled(readOnly)

                if draft.event != nil && !readOnly {
                    Section {
                        Button("Delete event", role: .destructive) { askDelete = true }
                    }
                }
            }
            .navigationTitle(draft.event == nil ? "New event" : "Event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if !isRecurring {
                            save(.thisEvent)
                        } else {
                            askSaveSpan = true
                        }
                    }
                    .disabled(!canSave)
                }
            }
            .onChange(of: draft.start) { old, new in
                // Keep the duration when the start moves.
                draft.end = new.addingTimeInterval(max(draft.end.timeIntervalSince(old), 0))
            }
            .confirmationDialog("Save repeating event", isPresented: $askSaveSpan, titleVisibility: .visible) {
                // A changed repeat rule can only apply from this event onwards.
                if draft.repeats == originalRepeat {
                    Button("This event only") { save(.thisEvent) }
                }
                Button("This and future events") { save(.futureEvents) }
            }
            .confirmationDialog("Delete this event?", isPresented: $askDelete, titleVisibility: .visible) {
                Button(isRecurring ? "Delete this event only" : "Delete", role: .destructive) { delete(.thisEvent) }
                if isRecurring {
                    Button("Delete this and future events", role: .destructive) { delete(.futureEvents) }
                }
            }
            .alert("Something went wrong", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK") {}
            } message: {
                Text(store.errorMessage ?? "")
            }
        }
    }

    private var components: DatePickerComponents {
        draft.isAllDay ? .date : [.date, .hourAndMinute]
    }

    private func label(minutes: Int) -> String {
        switch minutes {
        case 0: return "At start time"
        case 60: return "1 hour before"
        case 1440: return "1 day before"
        default: return "\(minutes) minutes before"
        }
    }

    private func save(_ span: EKSpan) {
        if store.save(draft, span: span) { dismiss() }
    }

    private func delete(_ span: EKSpan) {
        if let event = draft.event, store.delete(event, span: span) { dismiss() }
    }
}
