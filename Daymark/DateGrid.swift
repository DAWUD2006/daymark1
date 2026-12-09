import Foundation

/// Pure date and layout helpers (no UI, no EventKit).
enum DateGrid {
    static func days(from start: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: start) }
    }

    static func startOfWeek(_ date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    /// Six full weeks covering the month that contains `date`.
    static func monthDays(_ date: Date, calendar: Calendar = .current) -> [Date] {
        let first = calendar.dateInterval(of: .month, for: date)?.start ?? date
        return days(from: startOfWeek(first, calendar: calendar), count: 42, calendar: calendar)
    }

    static func overlaps(start: Date, end: Date, day: Date, calendar: Calendar = .current) -> Bool {
        let dayStart = calendar.startOfDay(for: day)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return false }
        return start < dayEnd && max(end, start.addingTimeInterval(1)) > dayStart
    }

    /// Places overlapping intervals side by side. Input must be sorted by start.
    static func columns(_ spans: [(start: Double, end: Double)]) -> [(column: Int, of: Int)] {
        var result = Array(repeating: (column: 0, of: 1), count: spans.count)
        var cluster: [Int] = []
        var columnEnds: [Double] = []
        var clusterEnd = -Double.infinity

        func close() {
            for i in cluster { result[i].of = columnEnds.count }
            cluster = []
            columnEnds = []
        }

        for (i, span) in spans.enumerated() {
            if span.start >= clusterEnd { close() }
            if let free = columnEnds.firstIndex(where: { $0 <= span.start }) {
                result[i].column = free
                columnEnds[free] = span.end
            } else {
                result[i].column = columnEnds.count
                columnEnds.append(span.end)
            }
            cluster.append(i)
            clusterEnd = max(clusterEnd, span.end)
        }
        close()
        return result
    }
}
