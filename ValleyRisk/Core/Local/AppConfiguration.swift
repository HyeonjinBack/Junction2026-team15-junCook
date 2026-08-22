//
//  AppConfiguration.swift
//  ValleyRisk
//

import Foundation

enum AppConfiguration {
    enum Key: String {
        case tourAPIServiceKey = "TOUR_API_SERVICE_KEY"
    }

    nonisolated static var tourAPIServiceKey: String? {
        tourAPIServiceKey(in: Bundle.main.infoDictionary ?? [:])
    }

    nonisolated static func tourAPIServiceKey(in infoDictionary: [String: Any]) -> String? {
        guard let value = value(
            for: .tourAPIServiceKey,
            infoDictionary: infoDictionary
        ) else {
            return nil
        }

        return value.removingPercentEncoding ?? value
    }

    nonisolated static func value(
        for key: Key,
        infoDictionary: [String: Any] = Bundle.main.infoDictionary ?? [:]
    ) -> String? {
        guard let rawValue = infoDictionary[key.rawValue] as? String else {
            return nil
        }

        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !value.contains("$(") else {
            return nil
        }

        return value
    }
}
