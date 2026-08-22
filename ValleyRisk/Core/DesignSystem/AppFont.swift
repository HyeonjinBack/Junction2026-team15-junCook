//
//  AppFont.swift
//  ValleyRisk
//

import SwiftUI
import UIKit

extension Font {
    enum Pretendard: String {
        case medium = "Pretendard-Medium"
        case semiBold = "Pretendard-SemiBold"
        case bold = "Pretendard-Bold"

        var systemWeight: Font.Weight {
            switch self {
            case .medium: .medium
            case .semiBold: .semibold
            case .bold: .bold
            }
        }
    }

    /// 폰트 파일이 번들에 없으면 시스템 폰트로 폴백합니다.
    static func pretendard(_ weight: Pretendard, size: CGFloat) -> Font {
        if UIFont(name: weight.rawValue, size: size) != nil {
            return .custom(weight.rawValue, size: size)
        }
        return .system(size: size, weight: weight.systemWeight)
    }
}
