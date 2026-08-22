//
//  WaterPlayEndpoint.swift
//  ValleyRisk
//

import Foundation

/// 행정안전부 생활안전지도 물놀이관리지역 엔드포인트입니다.
///
/// 공공데이터포털에 등록된 공식 오픈API는 지도 타일(WMS)만 제공해 속성을 읽을 수 없습니다.
/// 그래서 생활안전지도 웹 화면이 쓰는 조회용 엔드포인트를 그대로 사용합니다.
/// 인증키는 필요 없지만 공식 계약이 아니므로 응답 형식이 예고 없이 바뀔 수 있습니다.
///
/// 한 페이지에 10건씩만 내려오고 페이지 크기는 조정되지 않습니다.
nonisolated struct WaterPlayEndpoint: Requestable {
    let baseURL = "https://www.safemap.go.kr"
    let path: String
    let httpMethod: HTTPMethod = .post
    let queryParameters: Encodable? = nil
    let bodyParameters: Encodable?
    let headers: [String: String] = [:]
    /// 시도명이 한글이라 charset을 밝히지 않으면 서버가 0건으로 답합니다.
    let bodyEncoding: HTTPBodyEncoding = .formURLEncoded

    /// 시도 단위 물놀이관리지역 목록입니다.
    ///
    /// - Parameter totalCount: 첫 페이지 응답에서 받은 값입니다. 첫 요청에는 0을 넣습니다.
    static func managedAreas(
        sidoName: String = "경상북도",
        pageIndex: Int,
        totalCount: Int = 0
    ) -> WaterPlayEndpoint {
        WaterPlayEndpoint(
            path: "/wtrPlay/getSearchList.json",
            bodyParameters: [
                "sidoNm": sidoName,
                "sggNm": "",
                "plcType": "",
                "mngType": "",
                "pageIndex": String(pageIndex),
                "totalCount": String(totalCount)
            ]
        )
    }
}
