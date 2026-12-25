// SPDX-License-Identifier: GPL-2.0-only

import UIKit

/// Holds the window in landscape while the XMB is up, as the console's screen is; a game turns freely.
final class ARMSX3AppDelegate: NSObject, UIApplicationDelegate {
    @MainActor static var landscapeOnly = false {
        didSet {
            guard landscapeOnly != oldValue else { return }
            for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
                for window in scene.windows {
                    if #available(iOS 16.0, *) { window.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations() }
                    else { UIViewController.attemptRotationToDeviceOrientation() }
                }
                if landscapeOnly, #available(iOS 16.0, *) { scene.requestGeometryUpdate(.iOS(interfaceOrientations: .landscape)) }
            }
        }
    }

    // iOS 15.2 没有 Scene.backgroundTask，后台 URLSession 事件从这里接。
    func application(_ application: UIApplication,
                     handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        Task { @MainActor in
            await UpdateStore.finishBackgroundEvents()
            completionHandler()
        }
    }

    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if Self.landscapeOnly { return .landscape }
        // The same orientations Info.plist lists.
        return UIDevice.current.userInterfaceIdiom == .pad ? .all : .allButUpsideDown
    }
}
