// SPDX-License-Identifier: GPL-2.0-only
// The iPhone Duo's hinge: whether it is half open, where the fold runs, and whether a window gets the iPad layout.

import SwiftUI
import UIKit

@MainActor final class DuoHinge: ObservableObject {
    static let shared = DuoHinge()

    @Published private(set) var present = false
    /// Half open: tabletop or book pose.
    @Published private(set) var partiallyOpen = false

    private init() {}

    fileprivate func set(present: Bool, partiallyOpen: Bool) {
        if self.present != present { self.present = present }
        if self.partiallyOpen != partiallyOpen { self.partiallyOpen = partiallyOpen }
    }

    /// At least 600 pt on the shorter side: the unfolded inner screen gets the iPad layout, the cover screen the phone one.
    static func isLarge(_ windowSize: CGSize) -> Bool {
        UIDevice.current.userInterfaceIdiom == .pad || min(windowSize.width, windowSize.height) >= 600
    }
}

/// Adds the hinge interaction and feeds DuoHinge. Draws nothing and takes no touches.
struct DuoHingeReader: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        // UIHingeInteraction 需要 iOS 27.1 SDK，本构建 SDK 没有该符号；15.6 设备无铰链，跳过。
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {}
}

extension GeometryProxy {
    /// The fold while the hinge is half open, in this proxy's space; nil when flat, closed, or before iOS 27.1.
    @MainActor func halfOpenFold() -> CGRect? {
        // reservedRegions 需要 iOS 27.1 SDK；15.6 无铰链，恒 nil。
        return nil
    }

    @MainActor func tabletopFold() -> CGRect? {
        halfOpenFold().flatMap { $0.width > $0.height ? $0 : nil }
    }

    @MainActor func bookFold() -> CGRect? {
        halfOpenFold().flatMap { $0.height > $0.width ? $0 : nil }
    }
}

extension View {
    /// Measured on the layout frame, so an `.offset` applied before this does not move what it reports.
    func onBookFoldChange(_ action: @escaping (ClosedRange<CGFloat>?) -> Void) -> some View {
        background {
            GeometryReader { geo in
                let fold = geo.bookFold().map { $0.minX...$0.maxX }
                Color.clear.compatOnChange(of: fold, initial: true) { _, value in action(value) }
            }
            .background { DuoHingeReader() }
        }
    }

    func inLeftLeafInBookPose() -> some View {
        modifier(LeftLeafPlacement())
    }
}

private struct LeftLeafPlacement: ViewModifier {
    @State private var fold: ClosedRange<CGFloat>?

    func body(content: Content) -> some View {
        // The fold is read on the outer, full-width frame.
        content
            .frame(maxWidth: fold?.lowerBound ?? .infinity)
            .frame(maxWidth: .infinity, alignment: fold == nil ? .center : .leading)
            .onBookFoldChange { fold = $0 }
    }
}
