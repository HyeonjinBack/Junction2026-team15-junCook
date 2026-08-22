//
//  KMAAPIHubResponseDTO.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

nonisolated enum KMAAPIHubParsingError: Error {
    case emptyResponse
    case invalidCoordinate
    case invalidGrid
}

nonisolated struct KMAHubGridCoordinateDTO: Equatable {
    let gridX: Int
    let gridY: Int
    let longitude: Double?
    let latitude: Double?

    init(text: String) throws {
        let values = Self.dataLines(from: text)
            .flatMap(Self.numericValues(from:))

        guard values.count >= 2 else {
            throw KMAAPIHubParsingError.invalidCoordinate
        }

        let integerValues = values.compactMap { value -> Int? in
            guard value.rounded() == value else { return nil }
            return Int(value)
        }

        guard integerValues.count >= 2 else {
            throw KMAAPIHubParsingError.invalidCoordinate
        }

        gridX = integerValues[integerValues.count - 2]
        gridY = integerValues[integerValues.count - 1]
        longitude = values.first(where: { (123.0...133.0).contains($0) })
        latitude = values.first(where: { (31.0...44.0).contains($0) })
    }

    private static func dataLines(from text: String) -> [Substring] {
        text.split(whereSeparator: \.isNewline).filter { line in
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            return !trimmedLine.isEmpty && !trimmedLine.hasPrefix("#")
        }
    }

    private static func numericValues(from line: Substring) -> [Double] {
        line.split { character in
            character.isWhitespace || character == "," || character == "="
        }
        .compactMap { Double($0) }
    }
}

nonisolated struct KMAHubASCIIGridDTO: Equatable {
    private static let defaultXCount = 149
    private static let defaultYCount = 253

    let xCount: Int
    let yCount: Int
    let values: [Double?]

    init(text: String) throws {
        let lines = text.split(whereSeparator: \.isNewline).filter { line in
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            return !trimmedLine.isEmpty && !trimmedLine.hasPrefix("#")
        }

        guard let firstLine = lines.first else {
            throw KMAAPIHubParsingError.emptyResponse
        }

        let dimensions = Self.tokens(from: firstLine).compactMap { Int($0) }
        let dataLines: ArraySlice<Substring>

        if dimensions.count >= 2,
           dimensions[0] > 0,
           dimensions[1] > 0 {
            xCount = dimensions[0]
            yCount = dimensions[1]
            dataLines = lines.dropFirst()
        } else {
            xCount = Self.defaultXCount
            yCount = Self.defaultYCount
            dataLines = lines[...]
        }

        let parsedValues = dataLines.flatMap { line in
            Self.tokens(from: line).map(Self.measurement(from:))
        }
        let expectedValueCount = xCount * yCount
        guard parsedValues.count >= expectedValueCount else {
            throw KMAAPIHubParsingError.invalidGrid
        }

        values = Array(parsedValues.prefix(expectedValueCount))
    }

    func value(gridX: Int, gridY: Int) -> Double? {
        guard (1...xCount).contains(gridX), (1...yCount).contains(gridY) else {
            return nil
        }

        let index = (gridY - 1) * xCount + (gridX - 1)
        guard values.indices.contains(index) else { return nil }
        return values[index]
    }

    private static func tokens(from line: Substring) -> [Substring] {
        line.split { character in
            character.isWhitespace || character == "," || character == "="
        }
    }

    private static func measurement(from token: Substring) -> Double? {
        guard let value = Double(token) else { return nil }
        return value <= -90 ? nil : value
    }
}

nonisolated struct KMARadarMetadataDTO: Equatable {
    let filePath: String?
    let version: Int?
    let productType: Int?
    let observedAt: String?
    let generatedAt: String?
    let stationCount: Int?
    let xCount: Int?
    let yCount: Int?
    let verticalCount: Int?
    let horizontalResolutionMeters: Int?
    let dataCount: Int?
    let stationCodes: [String]

    init(text: String) {
        let lines = text.split(whereSeparator: \.isNewline)

        let metadata = lines.reduce(into: [String: String]()) { result, line in
            let components = line.split(separator: "=", maxSplits: 1)
            guard components.count == 2 else { return }

            let key = components[0].trimmingCharacters(in: .whitespaces)
            guard !key.contains("stn_cd"), !key.contains("data_code") else { return }

            let value = components[1]
                .trimmingCharacters(in: .whitespaces)
                .components(separatedBy: " (")
                .first?
                .trimmingCharacters(in: .whitespaces) ?? ""
            result[key] = value
        }

        filePath = metadata["file"]
        version = metadata["version"].flatMap(Int.init)
        productType = metadata["ptype"].flatMap(Int.init)
        observedAt = Self.validTimestamp(metadata["tm"])
        generatedAt = Self.validTimestamp(metadata["tm_in"])
        stationCount = Self.positiveInteger(metadata["num_stn"])
        xCount = Self.positiveInteger(metadata["nx"])
        yCount = Self.positiveInteger(metadata["ny"])
        verticalCount = Self.positiveInteger(metadata["nz"])
        horizontalResolutionMeters = Self.positiveInteger(metadata["dxy"])
        dataCount = Self.positiveInteger(metadata["num_data"])
        stationCodes = lines.compactMap(Self.stationCode(from:))
    }

    private static func positiveInteger(_ value: String?) -> Int? {
        guard let value, let integer = Int(value), integer > 0 else { return nil }
        return integer
    }

    private static func validTimestamp(_ value: String?) -> String? {
        guard let value, !value.hasPrefix("0000") else { return nil }
        return value
    }

    private static func stationCode(from line: Substring) -> String? {
        guard let range = line.range(of: "stn_cd =") else { return nil }

        let value = line[range.upperBound...]
            .split(separator: ",", maxSplits: 1)
            .first?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let value, !value.isEmpty else { return nil }
        return value
    }
}

nonisolated struct KMAWeatherWarningDTO: Equatable {
    let warnings: [Warning]

    init(text: String) {
        warnings = text
            .split(whereSeparator: \.isNewline)
            .compactMap(Warning.init(line:))
    }

    var gyeongbukWarnings: [Warning] {
        warnings.filter { warning in
            warning.upperRegionName.contains("경상북도") ||
            warning.upperRegionName.contains("경북") ||
            warning.regionName.contains("경상북도") ||
            warning.regionName.contains("경북")
        }
    }

    struct Warning: Equatable {
        let upperRegionCode: String
        let upperRegionName: String
        let regionCode: String
        let regionName: String
        let announcedAt: String
        let effectiveAt: String
        let warningType: String
        let level: String
        let command: String

        fileprivate init?(line: Substring) {
            let trimmedLine = line.trimmingCharacters(in: .whitespaces)
            guard !trimmedLine.isEmpty, !trimmedLine.hasPrefix("#") else {
                return nil
            }

            let fields = trimmedLine.split(whereSeparator: \.isWhitespace).map { String($0) }
            guard fields.count >= 9 else { return nil }

            upperRegionCode = fields[0]
            upperRegionName = fields[1]
            regionCode = fields[2]
            regionName = fields[3]
            announcedAt = fields[4]
            effectiveAt = fields[5]
            warningType = fields[6]
            level = fields[7]
            command = fields[8]
        }
    }
}
