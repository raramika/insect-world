import StoreKit
import UIKit

/// Shows Apple's in-app App Store page for a sister app.
/// If the page can't load, opens the app's App Store link instead.
@MainActor
final class StoreProductPresenter: NSObject, SKStoreProductViewControllerDelegate {
    static let shared = StoreProductPresenter()

    func present(_ app: SisterApp) {
        guard let itemID = Int(app.id), let presenter = Self.topViewController() else {
            openStorePage(for: app)
            return
        }

        let sheet = SKStoreProductViewController()
        sheet.delegate = self
        let parameters = [SKStoreProductParameterITunesItemIdentifier: NSNumber(value: itemID)]
        sheet.loadProduct(withParameters: parameters) { [weak self, weak sheet] loaded, _ in
            guard !loaded else { return }
            Task { @MainActor in
                guard let sheet, sheet.presentingViewController != nil else {
                    self?.openStorePage(for: app)
                    return
                }
                sheet.dismiss(animated: true) {
                    self?.openStorePage(for: app)
                }
            }
        }
        presenter.present(sheet, animated: true)
    }

    nonisolated func productViewControllerDidFinish(_ viewController: SKStoreProductViewController) {
        Task { @MainActor in
            viewController.dismiss(animated: true)
        }
    }

    private func openStorePage(for app: SisterApp) {
        UIApplication.shared.open(app.storeURL)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let scene = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        let window = scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first
        var top = window?.rootViewController
        while let presented = top?.presentedViewController, !presented.isBeingDismissed {
            top = presented
        }
        return top
    }
}
