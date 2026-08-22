//
//  ContentViewModel+CardMapping.swift
//  ValleyRisk
//

import Foundation

// MARK: - 표시 모델 매핑·위치 재정렬

extension ContentViewModel {
    var waterLevelWindowMinutes: Int { DashboardSummaryMapper.waterLevelWindowMinutes }

    /// 수집 결과를 표시 모델로 매핑해 화면 상태에 반영합니다.
    func applyDashboardMapping(
        valleys: [ValleyPoint],
        samples: [WeatherGridSample],
        water: RegionWaterLevelSummary?,
        dailyWater: RegionWaterLevelSummary?,
        rain: RegionRainfallSummary?,
        depth: RegionWaterPlaySummary?,
        floodStatuses: [String: FloodForecastStatus]?
    ) {
        dashboardSummary = DashboardSummaryMapper.summary(
            now: Date(),
            water: water,
            dailyWater: dailyWater
        )
        lastCardInputs = CardMappingInputs(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses
        )
        riskValleyCards = DashboardSummaryMapper.riskCards(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses,
            details: valleyDetailByName,
            facilityTags: { [weak self] coordinate in
                self?.facilityTags(near: coordinate) ?? []
            },
            userLocation: locationProvider.coordinate
        )
        searchItems = DashboardSummaryMapper.listItems(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses,
            details: valleyDetailByName,
            facilityTags: { [weak self] coordinate in
                self?.facilityTags(near: coordinate) ?? []
            }
        )
        searchRegions = DashboardSummaryMapper.regions(from: searchItems)
        searchDetails = DashboardSummaryMapper.detailDisplays(
            valleys: valleys,
            samples: samples,
            water: water,
            rain: rain,
            depth: depth,
            floodStatuses: floodStatuses,
            details: valleyDetailByName,
            facilityTags: { [weak self] coordinate in
                self?.facilityTags(near: coordinate) ?? []
            },
            rescueBoxCoordinates: { [store = rescueFacilityStore] coordinate in
                store?.coordinates(near: coordinate) ?? []
            },
            rescuerCoordinates: { [store = fireStationStore] coordinate in
                store?.coordinates(
                    near: coordinate,
                    category: nil,
                    radiusKilometers: RescueFacilityStore.rescuerRadiusKilometers
                ) ?? []
            }
        )
    }

    /// 화면 표시 모델과 계곡별 출력 원문이 모두 준비된 뒤 한 스냅샷으로 저장합니다.
    func saveDashboardSnapshot() {
        guard let summary = dashboardSummary else { return }

        DashboardSnapshotStore.save(
            DashboardSnapshot(
                savedAt: Date(),
                summary: summary,
                riskValleyCards: riskValleyCards,
                searchItems: searchItems,
                searchRegions: searchRegions,
                searchDetails: searchDetails,
                valleyDetailTexts: valleyDetailTexts
            )
        )
    }

    func remapRiskCards(userLocation: GeoCoordinate) {
        guard let inputs = lastCardInputs else { return }

        riskValleyCards = DashboardSummaryMapper.riskCards(
            valleys: inputs.valleys,
            samples: inputs.samples,
            water: inputs.water,
            rain: inputs.rain,
            depth: inputs.depth,
            floodStatuses: inputs.floodStatuses,
            details: valleyDetailByName,
            facilityTags: { [weak self] coordinate in
                self?.facilityTags(near: coordinate) ?? []
            },
            userLocation: userLocation
        )
        print("[대시보드] 위치 도착 → 근처 계곡 기준으로 카드 재정렬: " + riskValleyCards.map(\.name).joined(separator: ", "))
    }
}
