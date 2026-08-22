//
//  AppConfiguration.swift
//  ValleyRisk
//

import Foundation

enum AppConfiguration {
    enum Key: String {
        case tourAPIServiceKey = "TOUR_API_SERVICE_KEY"
        case kmaForecastServiceKey = "KMA_FORECAST_SERVICE_KEY"
        case kmaAPIHubAuthKey = "KMA_API_HUB_AUTH_KEY"
        case hydrologyServiceKey = "HYDROLOGY_SERVICE_KEY"
        case geminiAPIKey = "GEMINI_API_KEY"
    }

    nonisolated static var tourAPIServiceKey: String? {
        tourAPIServiceKey(in: Bundle.main.infoDictionary ?? [:])
    }

    nonisolated static var kmaForecastServiceKey: String? {
        decodedValue(for: .kmaForecastServiceKey)
    }

    nonisolated static var kmaAPIHubAuthKey: String? {
        decodedValue(for: .kmaAPIHubAuthKey)
    }

    nonisolated static var hydrologyServiceKey: String? {
        decodedValue(for: .hydrologyServiceKey)
    }

    nonisolated static var geminiAPIKey: String? {
        value(for: .geminiAPIKey)
    }

    nonisolated static func tourAPIServiceKey(in infoDictionary: [String: Any]) -> String? {
        decodedValue(for: .tourAPIServiceKey, infoDictionary: infoDictionary)
    }

    nonisolated static func decodedValue(
        for key: Key,
        infoDictionary: [String: Any] = Bundle.main.infoDictionary ?? [:]
    ) -> String? {
        guard let value = value(for: key, infoDictionary: infoDictionary) else {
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
