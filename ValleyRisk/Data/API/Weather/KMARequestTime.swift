//
//  KMARequestTime.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated struct KMARequestTime: Equatable {
    let date: String
    let time: String

    static func latestUltraShortObservation(
        from date: Date = Date(),
        calendar: Calendar = .korea
    ) -> KMARequestTime {
        let minute = calendar.component(.minute, from: date)
        let baseDate = minute >= 40 ? date : calendar.date(byAdding: .hour, value: -1, to: date) ?? date
        return make(from: baseDate, minute: 0, calendar: calendar)
    }

    static func latestUltraShortForecast(
        from date: Date = Date(),
        calendar: Calendar = .korea
    ) -> KMARequestTime {
        let minute = calendar.component(.minute, from: date)
        let baseDate = minute >= 45 ? date : calendar.date(byAdding: .hour, value: -1, to: date) ?? date
        return make(from: baseDate, minute: 30, calendar: calendar)
    }

    static func latestTenMinuteGrid(
        from date: Date = Date(),
        delayMinutes: Int = 20,
        calendar: Calendar = .korea
    ) -> KMARequestTime {
        let delayedDate = calendar.date(byAdding: .minute, value: -delayMinutes, to: date) ?? date
        let minute = calendar.component(.minute, from: delayedDate)
        return make(from: delayedDate, minute: minute / 10 * 10, calendar: calendar)
    }

    static func latestRadar(
        from date: Date = Date(),
        delayMinutes: Int = 10,
        calendar: Calendar = .korea
    ) -> KMARequestTime {
        let delayedDate = calendar.date(byAdding: .minute, value: -delayMinutes, to: date) ?? date
        let minute = calendar.component(.minute, from: delayedDate)
        return make(from: delayedDate, minute: minute / 5 * 5, calendar: calendar)
    }

    static func nextHourlyForecast(
        from date: Date = Date(),
        calendar: Calendar = .korea
    ) -> KMARequestTime {
        let nextHour = calendar.date(byAdding: .hour, value: 1, to: date) ?? date
        return make(from: nextHour, minute: 0, calendar: calendar)
    }

    var dateTime: String {
        date + time
    }

    var hourlyDateTime: String {
        date + String(time.prefix(2))
    }

    private static func make(
        from date: Date,
        minute: Int,
        calendar: Calendar
    ) -> KMARequestTime {
        var components = calendar.dateComponents([.year, .month, .day, .hour], from: date)
        components.minute = minute
        components.second = 0

        let normalizedDate = calendar.date(from: components) ?? date
        let dateFormatter = DateFormatter()
        dateFormatter.calendar = calendar
        dateFormatter.timeZone = calendar.timeZone
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyyMMdd"

        let timeFormatter = DateFormatter()
        timeFormatter.calendar = calendar
        timeFormatter.timeZone = calendar.timeZone
        timeFormatter.locale = Locale(identifier: "en_US_POSIX")
        timeFormatter.dateFormat = "HHmm"

        return KMARequestTime(
            date: dateFormatter.string(from: normalizedDate),
            time: timeFormatter.string(from: normalizedDate)
        )
    }
}

nonisolated private extension Calendar {
    static var korea: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "ko_KR")
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        return calendar
    }
}
