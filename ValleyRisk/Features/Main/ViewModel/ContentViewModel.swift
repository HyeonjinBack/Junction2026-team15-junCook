//
//  ContentViewModel.swift
//  ValleyRisk
//
//  Created by 백현진 on 8/22/26.
//

import Foundation

final class ContentViewModel {
    private let networkClient: NetworkClient

    init(networkClient: NetworkClient = NetworkClient()) {
        self.networkClient = networkClient
    }

    func fetchGyeongbukValleys() async {
        do {
            let endpoint = try TourAPIEndpoint.valleys()
            let request = try endpoint.makeURLrequest()
            let dto: TourAPIValleyResponseDTO = try await networkClient.request(for: request)
            let valleys = dto.response.body.items?.item ?? []

            printValleys(valleys, totalCount: dto.response.body.totalCount)

            if let valley = valleys.first {
                await printWeatherSources(for: valley)
                await printHydrologySources(for: valley)
            }
        } catch let networkError as NetworkError {
            print("[TourAPI] 경상북도 계곡 조회 실패: \(networkError.log())")
        } catch {
            print("[TourAPI] 경상북도 계곡 조회 실패: \(error.localizedDescription)")
        }
    }

    private func printValleys(
        _ valleys: [TourAPIValleyResponseDTO.Valley],
        totalCount: Int
    ) {
        print("========== 경상북도 계곡 목록 ==========")
        print("전체 결과: \(totalCount)개 / 현재 페이지: \(valleys.count)개")

        for (index, valley) in valleys.enumerated() {
            let title = valley.title ?? "이름 없음"
            let address = valley.address ?? "주소 없음"
            let latitude = valley.latitude.map { String($0) } ?? "위도 없음"
            let longitude = valley.longitude.map { String($0) } ?? "경도 없음"

            print(
                """

                [\(index + 1)] \(title)
                주소: \(address)
                위도: \(latitude)
                경도: \(longitude)
                콘텐츠 ID: \(valley.contentId ?? "없음")
                """
            )
        }

        print("======================================")
    }

    private func printWeatherSources(for valley: TourAPIValleyResponseDTO.Valley) async {
        guard
            let latitude = valley.latitude,
            let longitude = valley.longitude
        else {
            print("[기상 API] 기준 계곡의 위도·경도가 없어 조회를 건너뜁니다.")
            return
        }

        print("\n========== 기상 API 연동 확인 ==========")
        print("기준 계곡: \(valley.title ?? "이름 없음")")
        print("좌표: \(latitude), \(longitude)")

        guard let grid = await fetchKMAHubGrid(
            latitude: latitude,
            longitude: longitude
        ) else {
            print("기상 격자를 확인하지 못해 지점별 기상 조회를 중단합니다.")
            print("======================================")
            return
        }

        print("기상 격자: nx=\(grid.gridX), ny=\(grid.gridY)")

        await printForecastPortalData(gridX: grid.gridX, gridY: grid.gridY)
        await printTenMinuteHubData(gridX: grid.gridX, gridY: grid.gridY)
        await printRadarMetadata()
        print("======================================")
    }

    private func fetchKMAHubGrid(
        latitude: Double,
        longitude: Double
    ) async -> KMAHubGridCoordinateDTO? {
        do {
            let endpoint = try KMAAPIHubEndpoint.gridCoordinate(
                latitude: latitude,
                longitude: longitude
            )
            let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
            return try KMAHubGridCoordinateDTO(text: text)
        } catch let networkError as NetworkError {
            print("[APIHub 좌표변환] 조회 실패: \(networkError.log())")
            return nil
        } catch {
            print("[APIHub 좌표변환] 조회 실패: \(error.localizedDescription)")
            return nil
        }
    }

    private func printForecastPortalData(gridX: Int, gridY: Int) async {
        do {
            let observationEndpoint = try KMAForecastEndpoint.ultraShortObservation(
                baseTime: .latestUltraShortObservation(),
                gridX: gridX,
                gridY: gridY
            )
            let observationDTO: KMAForecastResponseDTO = try await networkClient.request(
                for: observationEndpoint.makeURLrequest()
            )

            print("\n[공공데이터포털 초단기실황]")
            printForecastItems(
                observationDTO.response.body?.items.item ?? [],
                categories: ["PTY", "RN1", "T1H", "WSD", "REH"]
            )
        } catch {
            print("[공공데이터포털 초단기실황] 조회 실패: \(error.localizedDescription)")
        }

        do {
            let forecastEndpoint = try KMAForecastEndpoint.ultraShortForecast(
                baseTime: .latestUltraShortForecast(),
                gridX: gridX,
                gridY: gridY
            )
            let forecastDTO: KMAForecastResponseDTO = try await networkClient.request(
                for: forecastEndpoint.makeURLrequest()
            )

            print("\n[공공데이터포털 초단기예보]")
            printForecastItems(
                forecastDTO.response.body?.items.item ?? [],
                categories: ["PTY", "RN1", "T1H", "WSD", "REH", "POP"]
            )
        } catch {
            print("[공공데이터포털 초단기예보] 조회 실패: \(error.localizedDescription)")
        }
    }

    private func printForecastItems(
        _ items: [KMAForecastResponseDTO.Item],
        categories: Set<String>
    ) {
        let filteredItems = items.filter { categories.contains($0.category) }

        guard !filteredItems.isEmpty else {
            print("필요 기상 요소 없음")
            return
        }

        for item in filteredItems {
            let forecastTimestamp = [item.forecastDate, item.forecastTime]
                .compactMap { $0 }
                .joined(separator: " ")
            let timestamp = forecastTimestamp.isEmpty
                ? "\(item.baseDate) \(item.baseTime)"
                : forecastTimestamp
            print("\(timestamp) | \(item.category)=\(item.value ?? "값 없음")")
        }
    }

    private func printTenMinuteHubData(gridX: Int, gridY: Int) async {
        let issueTime = KMARequestTime.latestTenMinuteGrid()
        let effectiveTime = KMARequestTime.nextHourlyForecast()
        let observationVariables = KMAAPIHubEndpoint.WeatherVariable.allCases.filter {
            $0 != .precipitationProbability
        }

        print("\n[기상청 APIHub 10분 실황 | \(issueTime.dateTime)]")
        for variable in observationVariables {
            do {
                let endpoint = try KMAAPIHubEndpoint.tenMinuteObservation(
                    issueTime: issueTime,
                    variable: variable
                )
                let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
                do {
                    let dto = try KMAHubASCIIGridDTO(text: text)
                    let value = dto.value(gridX: gridX, gridY: gridY)
                    print("\(variable.rawValue)=\(value.map { String($0) } ?? "값 없음")")
                } catch {
                    print("\(variable.rawValue)=파싱 실패 | 응답: \(responsePreview(text))")
                }
            } catch let networkError as NetworkError {
                print("\(variable.rawValue)=조회 실패(\(networkError.log()))")
            } catch {
                print("\(variable.rawValue)=조회 실패(\(error.localizedDescription))")
            }
        }

        print("\n[기상청 APIHub 10분 초단기예보 | \(effectiveTime.hourlyDateTime)]")
        for variable in KMAAPIHubEndpoint.WeatherVariable.allCases {
            do {
                let endpoint = try KMAAPIHubEndpoint.tenMinuteForecast(
                    issueTime: issueTime,
                    effectiveTime: effectiveTime,
                    variable: variable
                )
                let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
                do {
                    let dto = try KMAHubASCIIGridDTO(text: text)
                    let value = dto.value(gridX: gridX, gridY: gridY)
                    print("\(variable.rawValue)=\(value.map { String($0) } ?? "값 없음")")
                } catch {
                    print("\(variable.rawValue)=파싱 실패 | 응답: \(responsePreview(text))")
                }
            } catch let networkError as NetworkError {
                print("\(variable.rawValue)=조회 실패(\(networkError.log()))")
            } catch {
                print("\(variable.rawValue)=조회 실패(\(error.localizedDescription))")
            }
        }
    }

    private func printRadarMetadata() async {
        let observationTime = KMARequestTime.latestRadar()

        for product in KMAAPIHubEndpoint.RadarProduct.allCases {
            do {
                let endpoint = try KMAAPIHubEndpoint.radarMetadata(
                    product: product,
                    observationTime: observationTime
                )
                let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
                let dto = KMARadarMetadataDTO(text: text)

                print("\n[기상청 APIHub 레이더 \(product.rawValue)]")
                print("요청 기준시각: \(observationTime.dateTime)")
                print("관측시각: \(dto.observedAt ?? "확인 불가")")
                print("생성시각: \(dto.generatedAt ?? "확인 불가")")
                print(
                    "격자: \(dto.xCount.map(String.init) ?? "확인 불가") x " +
                    "\(dto.yCount.map(String.init) ?? "확인 불가")"
                )
                print("수평 해상도: \(dto.horizontalResolutionMeters.map { "\($0)m" } ?? "확인 불가")")

                let stationCount = dto.stationCount ?? dto.stationCodes.count
                let stationList = dto.stationCodes.isEmpty
                    ? "확인 불가"
                    : dto.stationCodes.joined(separator: ", ")
                print("사용 관측소: \(stationCount)개 [\(stationList)]")
            } catch let networkError as NetworkError {
                print("[기상청 APIHub 레이더 \(product.rawValue)] 조회 실패: \(networkError.log())")
            } catch {
                print("[기상청 APIHub 레이더 \(product.rawValue)] 조회 실패: \(error.localizedDescription)")
            }
        }
    }

    private func printGyeongbukWarnings() async {
        do {
            let endpoint = try KMAAPIHubEndpoint.weatherWarnings()
            let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
            let dto = KMAWeatherWarningDTO(text: text)

            print("\n[기상청 APIHub 경상북도 기상특보]")
            if dto.gyeongbukWarnings.isEmpty {
                print("현재 발효 중인 경상북도 특보 없음")
            } else {
                for warning in dto.gyeongbukWarnings {
                    print(
                        "\(warning.regionName) | 종류=\(warning.warningType) " +
                        "수준=\(warning.level) 명령=\(warning.command) " +
                        "발효=\(warning.effectiveAt)"
                    )
                }
            }
        } catch let networkError as NetworkError {
            print("[기상청 APIHub 경상북도 기상특보] 조회 실패: \(networkError.log())")
        } catch {
            print("[기상청 APIHub 경상북도 기상특보] 조회 실패: \(error.localizedDescription)")
        }
    }

    // MARK: - 수문 자료 (한강홍수통제소 표준수문DB)

    private func printHydrologySources(for valley: TourAPIValleyResponseDTO.Valley) async {
        guard
            let latitude = valley.latitude,
            let longitude = valley.longitude
        else {
            print("[수문 API] 기준 계곡의 위도·경도가 없어 조회를 건너뜁니다.")
            return
        }

        let coordinate = GeoCoordinate(latitude: latitude, longitude: longitude)

        print("\n========== 수문 API 연동 확인 ==========")
        print("기준 계곡: \(valley.title ?? "이름 없음")")

        await printNearestWaterLevel(for: coordinate)
        await printNearestRainfall(for: coordinate)
        await printFloodForecasts()
        print("======================================")
    }

    private func printNearestWaterLevel(for coordinate: GeoCoordinate) async {
        do {
            let stations: [WaterLevelStationDTO] = try await fetchHydrology(
                HydrologyEndpoint.stationList(.waterLevel)
            )
            let gyeongbukStations = stations.filter(\.isGyeongbuk)

            print("\n[한강홍수통제소 10분 수위]")
            print("경상북도 수위관측소: \(gyeongbukStations.count)개")

            guard let match = NearestStationFinder.nearest(
                to: coordinate,
                in: gyeongbukStations
            ) else {
                print("반경 \(Int(NearestStationFinder.defaultMaximumDistance))km 안에 수위관측소가 없습니다.")
                return
            }

            let station = match.station
            print("최근접 관측소: \(station.name ?? station.code) (\(String(format: "%.1f", match.distance))km)")

            let observations: [WaterLevelObservationDTO] = try await fetchHydrology(
                HydrologyEndpoint.observations(
                    .waterLevel,
                    stationCode: station.code,
                    from: .latestTenMinuteGrid(delayMinutes: 80),
                    to: .latestTenMinuteGrid()
                )
            )

            guard let latest = observations.first else {
                print("최근 수위 자료가 없습니다.")
                return
            }

            print("관측시각: \(latest.observedAt)")
            print("수위: \(latest.waterLevel.map { "\($0)m" } ?? "값 없음")")
            print("유량: \(latest.flowRate.map { "\($0)㎥/s" } ?? "값 없음")")

            // 응답은 최신순이므로 마지막 항목이 한 시간 전 값입니다.
            if let oldest = observations.last,
               let latestLevel = latest.waterLevel,
               let oldestLevel = oldest.waterLevel,
               observations.count > 1 {
                let change = latestLevel - oldestLevel
                print("최근 \(observations.count)개 구간 수위 변화: \(String(format: "%+.2f", change))m")
            }

            if station.hasWarningLevels {
                let levels = [
                    ("주의", station.attentionLevel),
                    ("경계", station.warningLevel),
                    ("경보", station.alertLevel),
                    ("심각", station.seriousLevel)
                ]
                .compactMap { name, level in level.map { "\(name) \($0)m" } }
                .joined(separator: " | ")

                print("기준수위: \(levels)")
            } else {
                print("기준수위: 미설정 관측소")
            }
        } catch let networkError as NetworkError {
            print("[한강홍수통제소 10분 수위] 조회 실패: \(maskCredentials(networkError.log()))")
        } catch {
            print("[한강홍수통제소 10분 수위] 조회 실패: \(maskCredentials("\(error)"))")
        }
    }

    private func printNearestRainfall(for coordinate: GeoCoordinate) async {
        do {
            let stations: [RainfallStationDTO] = try await fetchHydrology(
                HydrologyEndpoint.stationList(.rainfall)
            )
            let gyeongbukStations = stations.filter(\.isGyeongbuk)

            print("\n[한강홍수통제소 10분 우량]")
            print("경상북도 우량관측소: \(gyeongbukStations.count)개")

            guard let match = NearestStationFinder.nearest(
                to: coordinate,
                in: gyeongbukStations
            ) else {
                print("반경 \(Int(NearestStationFinder.defaultMaximumDistance))km 안에 우량관측소가 없습니다.")
                return
            }

            let station = match.station
            print("최근접 관측소: \(station.name ?? station.code) (\(String(format: "%.1f", match.distance))km)")

            let observations: [RainfallObservationDTO] = try await fetchHydrology(
                HydrologyEndpoint.observations(
                    .rainfall,
                    stationCode: station.code,
                    from: .latestTenMinuteGrid(delayMinutes: 80),
                    to: .latestTenMinuteGrid()
                )
            )

            guard let latest = observations.first else {
                print("최근 강수량 자료가 없습니다.")
                return
            }

            print("관측시각: \(latest.observedAt)")
            print("10분 강수량: \(latest.rainfall.map { "\($0)mm" } ?? "값 없음")")

            // 값이 하나도 없는 관측소가 있어 누적 0mm와 미관측을 구분해야 합니다.
            let measuredRainfall = observations.compactMap(\.rainfall)
            if measuredRainfall.isEmpty {
                print("최근 \(observations.count)개 구간 누적 강수량: 값 없음 (미관측 관측소)")
            } else {
                let accumulated = measuredRainfall.reduce(0, +)
                print(
                    "최근 \(observations.count)개 구간 누적 강수량: " +
                    "\(String(format: "%.1f", accumulated))mm (\(measuredRainfall.count)개 구간 관측)"
                )
            }
        } catch let networkError as NetworkError {
            print("[한강홍수통제소 10분 우량] 조회 실패: \(maskCredentials(networkError.log()))")
        } catch {
            print("[한강홍수통제소 10분 우량] 조회 실패: \(maskCredentials("\(error)"))")
        }
    }

    private func printFloodForecasts() async {
        do {
            let forecasts: [FloodForecastDTO] = try await fetchHydrology(
                HydrologyEndpoint.floodForecasts()
            )

            print("\n[한강홍수통제소 홍수예보발령]")
            if forecasts.isEmpty {
                print("현재 발령 중인 홍수예보 없음")
            } else {
                for forecast in forecasts {
                    print(forecast.summary)
                }
            }
        } catch let networkError as NetworkError {
            print("[한강홍수통제소 홍수예보발령] 조회 실패: \(maskCredentials(networkError.log()))")
        } catch {
            print("[한강홍수통제소 홍수예보발령] 조회 실패: \(maskCredentials("\(error)"))")
        }
    }

    private func fetchHydrology<Content: Decodable>(
        _ endpoint: HydrologyEndpoint
    ) async throws -> [Content] {
        let dto: HydrologyResponseDTO<Content> = try await networkClient.request(
            for: endpoint.makeURLrequest()
        )
        return try dto.items
    }

    private func responsePreview(_ text: String) -> String {
        let preview = maskCredentials(
            text
                .replacingOccurrences(of: "\r", with: " ")
                .replacingOccurrences(of: "\n", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        )

        return String(preview.prefix(200))
    }

    /// 로그에 인증키가 섞여 나가지 않도록 가립니다.
    ///
    /// 수문 API는 인증키를 URL 경로에 담기 때문에 오류 메시지에 그대로 노출될 수 있습니다.
    private func maskCredentials(_ text: String) -> String {
        let credentials = [
            AppConfiguration.kmaAPIHubAuthKey,
            AppConfiguration.kmaForecastServiceKey,
            AppConfiguration.tourAPIServiceKey,
            AppConfiguration.hydrologyServiceKey
        ]

        return credentials.compactMap { $0 }.reduce(text) { masked, credential in
            guard !credential.isEmpty else { return masked }
            return masked.replacingOccurrences(of: credential, with: "<redacted>")
        }
    }
}
