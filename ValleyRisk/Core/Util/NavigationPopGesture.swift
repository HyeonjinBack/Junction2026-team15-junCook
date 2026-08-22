//
//  NavigationPopGesture.swift
//  ValleyRisk
//

import UIKit

/// 내비게이션 바를 숨긴 화면(계곡 상세 등)에서도 왼쪽 가장자리 스와이프로
/// 뒤로 가기가 동작하게 합니다.
///
/// SwiftUI가 back 버튼을 숨기면 시스템이 interactive pop 제스처까지 꺼 버리므로,
/// 델리게이트를 되살려 스택에 화면이 쌓여 있을 때만 제스처를 허용합니다.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    override open func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}
