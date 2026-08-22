//
//  ContentViewModel+SummaryPipeline.swift
//  ValleyRisk
//

import Foundation

// MARK: - 요약 수집 파이프라인

extension ContentViewModel {
    func fetchGyeongbukSummary() async {
        guard !isLoadingSummary else { return }
        isLoadingSummary = true
        defer { isLoadingSummary = false }

        locationProvider.request()

        let valleys: [ValleyPoint]

        do {
            valleys = try await fetchValleyPoints()
        } catch let networkError as NetworkError {
            print("[요약] 경상북도 계곡 목록 조회 실패: \(networkError.log())")
            return
        } catch {
            print("[요약] 경상북도 계곡 목록 조회 실패: \(maskCredentials("\(error)"))")
            return
        }

        guard !valleys.isEmpty else {
            print("[요약] 좌표가 있는 경상북도 계곡이 없습니다.")
            return
        }

        let fetchStartedAt = Date()
        let issueTime = KMARequestTime.latestTenMinuteGrid()

        // 60분/하루 수위 조회가 관측소 제원을 공유하므로 캐시를 먼저 채워 중복 호출을 막습니다.
        _ = try? await waterLevelStations()

        // 서로 독립인 조회를 동시에 던져 로딩 시간을 가장 느린 하나로 줄입니다.
        async let samplesTask = fetchWeatherSamples(for: valleys, issueTime: issueTime)
        async let waterTask = fetchWaterLevelSummary(for: valleys)
        async let dailyWaterTask = fetchDailyWaterLevelSummary(for: valleys)
        async let rainTask = fetchRainfallSummary(for: valleys)
        async let depthTask = fetchWaterPlaySummary(for: valleys)
        async let floodForecastsTask = fetchFloodForecasts()

        let samples = await samplesTask
        let weather = RegionSummaryBuilder.weather(samples: samples)
        let water = await waterTask
        let rain = await rainTask
        let depth = await depthTask
        let floodForecasts = await floodForecastsTask
        let floodStatuses = floodForecasts.map(RegionSummaryBuilder.floodForecastStatuses)
        let dailyWater = await dailyWaterTask

        applyDashboardMapping(
            valleys: valleys,
            samples: samples,
            water: water,
            dailyWater: dailyWater,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses
        )
        print(String(format: "[대시보드] 수집~매핑 %.1f초", Date().timeIntervalSince(fetchStartedAt)))
        printDashboardMapping()

        printSummary(
            issueTime: issueTime,
            weather: weather,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses
        )
        valleyDetailTexts = printValleyDetails(
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses
        )
        saveDashboardSnapshot()
    }

    private func fetchValleyPoints() async throws -> [ValleyPoint] {
        let valleys: [TourAPIValleyResponseDTO.Valley]
        if let cachedValleys {
            valleys = cachedValleys
        } else {
            let endpoint = try TourAPIEndpoint.valleys(numOfRows: 200)
            let dto: TourAPIValleyResponseDTO = try await networkClient.request(
                for: endpoint.makeURLrequest()
            )
            valleys = dto.response.body.items?.item ?? []
            cachedValleys = valleys
        }

        return valleys.compactMap { valley in
            guard
                let latitude = valley.latitude,
                let longitude = valley.longitude
            else {
                return nil
            }

            let name = valley.title ?? "이름 없음"
            // TourAPI 이미지가 http로 내려와 ATS에 막히므로 https로 승격합니다.
            valleyDetailByName[name] = DashboardValleyDetail(
                address: valley.address,
                imageURL: (valley.firstImageThumbnail ?? valley.firstImage)
                    .map { $0.replacingOccurrences(of: "http://", with: "https://") }
                    .flatMap(URL.init(string:))
            )

            return ValleyPoint(
                id: valley.contentId,
                name: name,
                coordinate: GeoCoordinate(latitude: latitude, longitude: longitude)
            )
        }
    }

    private func fetchWeatherSamples(
        for valleys: [ValleyPoint],
        issueTime: KMARequestTime
    ) async -> [WeatherGridSample] {
        async let temperatureGrid = fetchWeatherGrid(.temperature, issueTime: issueTime)
        async let windSpeedGrid = fetchWeatherGrid(.windSpeed, issueTime: issueTime)
        async let precipitationGrid = fetchWeatherGrid(.precipitationType, issueTime: issueTime)

        return await RegionSummaryBuilder.weatherSamples(
            valleys: valleys,
            temperatureGrid: temperatureGrid,
            windSpeedGrid: windSpeedGrid,
            precipitationGrid: precipitationGrid
        )
    }

    private func fetchWeatherGrid(
        _ variable: KMAAPIHubEndpoint.WeatherVariable,
        issueTime: KMARequestTime
    ) async -> KMAHubASCIIGridDTO? {
        do {
            let endpoint = try KMAAPIHubEndpoint.tenMinuteObservation(
                issueTime: issueTime,
                variable: variable
            )
            let text = try await networkClient.requestText(for: endpoint.makeURLrequest())
            return try KMAHubASCIIGridDTO(text: text)
        } catch let networkError as NetworkError {
            print("[요약] \(variable.rawValue) 격자 조회 실패: \(networkError.log())")
            return nil
        } catch {
            print("[요약] \(variable.rawValue) 격자 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    private func fetchWaterLevelSummary(for valleys: [ValleyPoint]) async -> RegionWaterLevelSummary? {
        do {
            let stations = try await waterLevelStations()
            let gyeongbukStations = stations.filter(\.isGyeongbuk)
            let stationCodes = RegionSummaryBuilder.nearestStationCodes(
                valleys: valleys,
                stations: gyeongbukStations
            )
            let trends = await fetchWaterLevelTrends(stationCodes: stationCodes)

            return RegionSummaryBuilder.waterLevel(
                valleys: valleys,
                stations: gyeongbukStations,
                trends: trends
            )
        } catch let networkError as NetworkError {
            print("[요약] 수위 자료 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 수위 자료 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    private func fetchWaterLevelTrends(stationCodes: [String]) async -> [String: WaterLevelTrend] {
        let startTime = KMARequestTime.latestTenMinuteGrid(delayMinutes: waterLevelWindowMinutes + 20)
        let endTime = KMARequestTime.latestTenMinuteGrid()

        return await withTaskGroup(of: WaterLevelTrend?.self) { group in
            for stationCode in stationCodes {
                group.addTask { [weak self] in
                    guard let self else { return nil }

                    guard let endpoint = try? HydrologyEndpoint.observations(
                        .waterLevel,
                        stationCode: stationCode,
                        from: startTime,
                        to: endTime
                    ) else {
                        return nil
                    }

                    let observations: [WaterLevelObservationDTO]? = try? await self.fetchHydrology(endpoint)
                    guard let observations else { return nil }

                    return WaterLevelTrend(stationCode: stationCode, observations: observations)
                }
            }

            return await group.reduce(into: [String: WaterLevelTrend]()) { result, trend in
                guard let trend else { return }
                result[trend.stationCode] = trend
            }
        }
    }

    private func waterLevelStations() async throws -> [WaterLevelStationDTO] {
        if let cachedWaterLevelStations {
            return cachedWaterLevelStations
        }

        let stations: [WaterLevelStationDTO] = try await fetchHydrology(
            HydrologyEndpoint.stationList(.waterLevel)
        )
        cachedWaterLevelStations = stations
        return stations
    }

    private func fetchDailyWaterLevelSummary(for valleys: [ValleyPoint]) async -> RegionWaterLevelSummary? {
        do {
            let stations = try await waterLevelStations()
            let gyeongbukStations = stations.filter(\.isGyeongbuk)
            let stationCodes = RegionSummaryBuilder.nearestStationCodes(
                valleys: valleys,
                stations: gyeongbukStations
            )
            let trends = await fetchDailyWaterLevelTrends(stationCodes: stationCodes)

            return RegionSummaryBuilder.waterLevel(
                valleys: valleys,
                stations: gyeongbukStations,
                trends: trends
            )
        } catch let networkError as NetworkError {
            print("[요약] 하루 수위 자료 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 하루 수위 자료 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    private func fetchDailyWaterLevelTrends(stationCodes: [String]) async -> [String: WaterLevelTrend] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current

        let startTime = KMARequestTime.latestTenMinuteGrid(
            from: calendar.startOfDay(for: Date()),
            delayMinutes: 0
        )
        let endTime = KMARequestTime.latestTenMinuteGrid()

        return await withTaskGroup(of: WaterLevelTrend?.self) { group in
            for stationCode in stationCodes {
                group.addTask { [weak self] in
                    guard let self else { return nil }

                    guard let endpoint = try? HydrologyEndpoint.observations(
                        .waterLevel,
                        stationCode: stationCode,
                        from: startTime,
                        to: endTime
                    ) else {
                        return nil
                    }

                    let observations: [WaterLevelObservationDTO]? = try? await self.fetchHydrology(endpoint)
                    guard let observations else { return nil }

                    return WaterLevelTrend(stationCode: stationCode, observations: observations)
                }
            }

            return await group.reduce(into: [String: WaterLevelTrend]()) { result, trend in
                guard let trend else { return }
                result[trend.stationCode] = trend
            }
        }
    }

    private func fetchRainfallSummary(for valleys: [ValleyPoint]) async -> RegionRainfallSummary? {
        do {
            let stations: [RainfallStationDTO] = try await fetchHydrology(
                HydrologyEndpoint.stationList(.rainfall)
            )
            let gyeongbukStations = stations.filter(\.isGyeongbuk)
            let stationCodes = RegionSummaryBuilder.nearestStationCodes(
                valleys: valleys,
                stations: gyeongbukStations
            )
            let trends = await fetchRainfallTrends(stationCodes: stationCodes)

            return RegionSummaryBuilder.rainfall(
                valleys: valleys,
                stations: gyeongbukStations,
                trends: trends
            )
        } catch let networkError as NetworkError {
            print("[요약] 강수량 자료 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 강수량 자료 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    private func fetchRainfallTrends(stationCodes: [String]) async -> [String: RainfallTrend] {
        let startTime = KMARequestTime.latestTenMinuteGrid(delayMinutes: waterLevelWindowMinutes + 20)
        let endTime = KMARequestTime.latestTenMinuteGrid()

        return await withTaskGroup(of: RainfallTrend?.self) { group in
            for stationCode in stationCodes {
                group.addTask { [weak self] in
                    guard let self else { return nil }

                    guard let endpoint = try? HydrologyEndpoint.observations(
                        .rainfall,
                        stationCode: stationCode,
                        from: startTime,
                        to: endTime
                    ) else {
                        return nil
                    }

                    let observations: [RainfallObservationDTO]? = try? await self.fetchHydrology(endpoint)
                    guard let observations else { return nil }

                    return RainfallTrend(stationCode: stationCode, observations: observations)
                }
            }

            return await group.reduce(into: [String: RainfallTrend]()) { result, trend in
                guard let trend else { return }
                result[trend.stationCode] = trend
            }
        }
    }

    private func fetchFloodForecasts() async -> [FloodForecastDTO]? {
        do {
            return try await fetchHydrology(HydrologyEndpoint.floodForecasts())
        } catch let networkError as NetworkError {
            print("[요약] 홍수예보 조회 실패: \(maskCredentials(networkError.log()))")
            return nil
        } catch {
            print("[요약] 홍수예보 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    private func fetchWaterPlaySummary(for valleys: [ValleyPoint]) async -> RegionWaterPlaySummary? {
        guard let areas = await loadWaterPlayAreas() else { return nil }

        let matches = RegionSummaryBuilder.waterPlay(valleys: valleys, areas: areas)
        return RegionSummaryBuilder.waterPlaySummary(matches: matches, valleys: valleys)
    }

    private func loadWaterPlayAreas() async -> [WaterPlayAreaDTO]? {
        if let cachedAreas = waterPlayCache.load() {
            print("[요약] 물놀이관리지역 캐시 사용: \(cachedAreas.count)곳 (네트워크 호출 없음)")
            return cachedAreas
        }

        guard let areas = await fetchAllWaterPlayAreas() else { return nil }

        waterPlayCache.save(areas)
        return areas
    }

    private func fetchAllWaterPlayAreas() async -> [WaterPlayAreaDTO]? {
        do {
            let firstPage = try await fetchWaterPlayPage(pageIndex: 1, totalCount: 0)
            guard firstPage.totalCount > 0 else {
                print("[요약] 물놀이관리지역 자료가 없습니다.")
                return nil
            }

            let pageSize = max(firstPage.result.count, 1)
            let pageCount = (firstPage.totalCount + pageSize - 1) / pageSize
            var areas = firstPage.result

            if pageCount > 1 {
                areas += await withTaskGroup(of: [WaterPlayAreaDTO].self) { group in
                    for pageIndex in 2...pageCount {
                        group.addTask { [weak self] in
                            guard let self else { return [] }
                            let page = try? await self.fetchWaterPlayPage(
                                pageIndex: pageIndex,
                                totalCount: firstPage.totalCount
                            )
                            return page?.result ?? []
                        }
                    }

                    return await group.reduce(into: [WaterPlayAreaDTO]()) { $0 += $1 }
                }
            }

            print("[요약] 물놀이관리지역 새로 받음: \(areas.count)곳 (\(pageCount)회 호출, 하루 동안 캐시)")
            return areas
        } catch let networkError as NetworkError {
            print("[요약] 물놀이관리지역 조회 실패: \(networkError.log())")
            return nil
        } catch {
            print("[요약] 물놀이관리지역 조회 실패: \(maskCredentials("\(error)"))")
            return nil
        }
    }

    private func fetchWaterPlayPage(pageIndex: Int, totalCount: Int) async throws -> WaterPlayResponseDTO {
        let endpoint = WaterPlayEndpoint.managedAreas(
            sidoName: Self.targetSidoName,
            pageIndex: pageIndex,
            totalCount: totalCount
        )
        return try await networkClient.request(for: endpoint.makeURLrequest())
    }

    func fetchHydrology<Content: Decodable>(
        _ endpoint: HydrologyEndpoint
    ) async throws -> [Content] {
        let dto: HydrologyResponseDTO<Content> = try await networkClient.request(
            for: endpoint.makeURLrequest()
        )
        return try dto.items
    }
}
