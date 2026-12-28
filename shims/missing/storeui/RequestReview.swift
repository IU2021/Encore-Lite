// RequestReviewAction from _StoreKit_SwiftUI (iOS 16) on iOS 15.6.
// Module _StoreKit_SwiftUI (module-abi-name).
import StoreKit
import SwiftUI
import UIKit

public struct RequestReviewAction {
    public init() {}

    public func callAsFunction() {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first {
            SKStoreReviewController.requestReview(in: scene)
        }
    }
}

extension EnvironmentValues {
    public var requestReview: RequestReviewAction { RequestReviewAction() }
}
