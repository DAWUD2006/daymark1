import SwiftUI

@main
struct DaymarkApp: App {
    @State private var store = CalendarStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(store)
                .tint(.indigo)
        }
    }
}
