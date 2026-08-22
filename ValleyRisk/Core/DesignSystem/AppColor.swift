//
//  AppColor.swift
//  ValleyRisk
//

import SwiftUI

extension Color {
    init(hex: UInt, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// 강조 텍스트, 게이지 채움, 예측 박스
    static let appBlue = Color(hex: 0x0088FF)
    /// 시설 태그·델타 칩 배경
    static let appBlue10 = Color(hex: 0x0088FF, opacity: 0.1)
    /// 위험 배지
    static let appRed = Color(hex: 0xFF383C)
    /// 보통 등급 배지
    static let appYellow = Color(hex: 0xFFCC00)
    /// 양호 등급 배지·유지 추세
    static let appGreen = Color(hex: 0x34C759)
    /// 화면 배경
    static let appBg = Color(hex: 0xF5F5F5)
    /// 요약 칩 배경, 게이지 트랙
    static let appGray200 = Color(hex: 0xEAEAEA)
    /// 섹션 부제
    static let appGray400 = Color(hex: 0x999999)
    /// 날짜, 주소, 라벨
    static let appGray500 = Color(hex: 0x767676)
    /// 값 텍스트
    static let appGray700 = Color(hex: 0x404040)
    /// 상세 섹션 타이틀
    static let appGray600 = Color(hex: 0x505050)
    /// 지역 칩 테두리
    static let appGray300 = Color(hex: 0xDADADA)
    /// 상세 구분면·미보유 배지 배경
    static let appGray100 = Color(hex: 0xF2F2F2)
}
