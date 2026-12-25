// SPDX-License-Identifier: GPL-2.0-only
// iOS 15.2 回移植垫片：onChange 双参、sheet detents、scroll 背景、几何变化等 modifier。
// 16+/17+ 走系统 API；15 走近似实现，视觉差异见回移植报告。

import SwiftUI
import UIKit

// MARK: - onChange(of:) 双参 / initial（iOS 17 形态）

private struct CompatOnChangeModifier<Value: Equatable>: ViewModifier {
    let value: Value
    let initial: Bool
    let action: (Value, Value) -> Void
    @State private var old: Value
    @State private var didInitial = false
    // Reference box, so dispatch state is shared across struct copies and
    // async closures never capture the modifier itself.
    private final class DispatchBox { var dispatching = false }
    @State private var box = DispatchBox()

    init(value: Value, initial: Bool, action: @escaping (Value, Value) -> Void) {
        self.value = value
        self.initial = initial
        self.action = action
        _old = State(initialValue: value)
    }

    // ios15-compat: the initial action is deferred one runloop and fired once.
    // Firing it synchronously in onAppear published into root-observed
    // singletons (XmbLibraryCover) during the first view update, which
    // re-entered the whole tree; on iOS 15 that recursion is a stack-overflow
    // candidate for the nodyn launch crash. A change that arrives while an
    // action is already on the stack is likewise deferred, breaking any
    // synchronous publish -> recompute -> onChange cycle.
    private func dispatch(_ previous: Value, _ new: Value) {
        let box = box
        let action = self.action
        if box.dispatching {
            DispatchQueue.main.async { action(previous, new) }
            return
        }
        box.dispatching = true
        action(previous, new)
        box.dispatching = false
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: value) { new in
                guard new != old else { return }
                let previous = old
                old = new
                dispatch(previous, new)
            }
            .onAppear {
                if initial, !didInitial {
                    didInitial = true
                    let value = value
                    let box = box
                    let action = self.action
                    DispatchQueue.main.async {
                        if box.dispatching {
                            DispatchQueue.main.async { action(value, value) }
                        } else {
                            box.dispatching = true
                            action(value, value)
                            box.dispatching = false
                        }
                    }
                }
            }
    }
}

extension View {
    func compatOnChange<Value: Equatable>(
        of value: Value,
        initial: Bool = false,
        action: @escaping (Value, Value) -> Void
    ) -> some View {
        modifier(CompatOnChangeModifier(value: value, initial: initial, action: action))
    }

    func compatOnChange<Value: Equatable>(
        of value: Value,
        initial: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        modifier(CompatOnChangeModifier(value: value, initial: initial) { _, _ in action() })
    }
}

// MARK: - Sheet 配置（detents / drag indicator / 背景，iOS 16+ modifier）

enum CompatDetent {
    case medium
    case large
}

/// 在 15 上找到所在 sheet 的 UISheetPresentationController 并配置。
private struct CompatSheetConfigurator: UIViewRepresentable {
    var detents: [CompatDetent]?
    var grabberVisible: Bool?
    var clearBackground = false

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        let detents = detents
        let grabberVisible = grabberVisible
        let clearBackground = clearBackground
        DispatchQueue.main.async {
            var responder: UIResponder? = view
            var controller: UIViewController?
            while let current = responder {
                if let viewController = current as? UIViewController {
                    controller = viewController
                    break
                }
                responder = current.next
            }
            guard let controller, let sheet = controller.sheetPresentationController else { return }
            if let detents {
                sheet.detents = detents.map { $0 == .medium ? .medium() : .large() }
            }
            if let grabberVisible {
                sheet.prefersGrabberVisible = grabberVisible
            }
            if clearBackground {
                controller.view.backgroundColor = .clear
            }
        }
    }
}

extension View {
    @ViewBuilder
    func compatPresentationDetents(_ detents: [CompatDetent]) -> some View {
        if #available(iOS 16.0, *) {
            presentationDetents(Set(detents.map { $0 == .medium ? PresentationDetent.medium : .large }))
        } else {
            background(CompatSheetConfigurator(detents: detents))
        }
    }

    @ViewBuilder
    func compatPresentationDragIndicator(visible: Bool) -> some View {
        if #available(iOS 16.0, *) {
            presentationDragIndicator(visible ? .visible : .hidden)
        } else {
            background(CompatSheetConfigurator(grabberVisible: visible))
        }
    }

    @ViewBuilder
    func compatPresentationBackgroundClear() -> some View {
        if #available(iOS 16.4, *) {
            presentationBackground(.clear)
        } else {
            background(CompatSheetConfigurator(clearBackground: true))
        }
    }
}

// MARK: - scrollContentBackground(.hidden)（iOS 16+）

private struct CompatClearScrollBackground: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        DispatchQueue.main.async {
            var ancestor = view.superview
            var depth = 0
            while let current = ancestor, depth < 8 {
                if let scroll = Self.firstScrollView(in: current, excluding: view) {
                    scroll.backgroundColor = .clear
                    return
                }
                ancestor = current.superview
                depth += 1
            }
        }
    }

    private static func firstScrollView(in root: UIView, excluding excluded: UIView) -> UIScrollView? {
        for subview in root.subviews where subview !== excluded {
            if let scroll = subview as? UIScrollView {
                return scroll
            }
            if let found = firstScrollView(in: subview, excluding: excluded) {
                return found
            }
        }
        return nil
    }
}

extension View {
    @ViewBuilder
    func compatScrollContentBackgroundHidden() -> some View {
        if #available(iOS 16.0, *) {
            scrollContentBackground(.hidden)
        } else {
            background(CompatClearScrollBackground())
        }
    }

    @ViewBuilder
    func compatContentTransitionOpacity() -> some View {
        if #available(iOS 16.0, *) {
            contentTransition(.opacity)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatFocusEffectDisabled() -> some View {
        if #available(iOS 17.0, *) {
            focusEffectDisabled()
        } else {
            self
        }
    }

    @ViewBuilder
    func compatFocusable(_ focusable: Bool) -> some View {
        if #available(iOS 17.0, *) {
            self.focusable(focusable)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatScrollIndicatorsVisible() -> some View {
        if #available(iOS 16.0, *) {
            scrollIndicators(.visible)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatScrollIndicatorsFlash() -> some View {
        if #available(iOS 17.0, *) {
            scrollIndicatorsFlash(onAppear: true)
        } else {
            self
        }
    }

    @ViewBuilder
    func compatScrollTargetLayout() -> some View {
        if #available(iOS 17.0, *) {
            scrollTargetLayout()
        } else {
            self
        }
    }
}

enum CompatButtonBorderShape {
    case circle
    case capsule
}

extension View {
    @ViewBuilder
    func compatButtonBorderShape(_ shape: CompatButtonBorderShape) -> some View {
        if shape == .circle, #available(iOS 17.0, *) {
            buttonBorderShape(.circle)
        } else if shape == .capsule, #available(iOS 16.0, *) {
            buttonBorderShape(.capsule)
        } else if shape == .circle {
            clipShape(Circle())
        } else {
            clipShape(Capsule())
        }
    }
}

enum CompatContentMarginEdge {
    case vertical
    case bottom
}

extension View {
    /// contentMargins（iOS 17+）：15 上无等价，滚动内容边距差异接受。
    @ViewBuilder
    func compatContentMargins(_ edge: CompatContentMarginEdge, _ length: CGFloat) -> some View {
        if #available(iOS 17.0, *) {
            contentMargins(edge == .vertical ? .vertical : .bottom, length, for: .scrollContent)
        } else {
            self
        }
    }
}

// MARK: - onGeometryChange（iOS 18+）

private struct CompatGeometryKey<Value: Equatable>: PreferenceKey {
    static var defaultValue: Value? { nil }

    static func reduce(value: inout Value?, nextValue: () -> Value?) {
        if let next = nextValue() {
            value = next
        }
    }
}

private struct CompatOnGeometryChangeModifier<Value: Equatable>: ViewModifier {
    let transform: (GeometryProxy) -> Value
    let action: (Value) -> Void
    @State private var last: Value?

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onGeometryChange(for: Value.self, of: transform, action: action)
        } else {
            content
                .background(
                    GeometryReader { proxy in
                        Color.clear.preference(key: CompatGeometryKey<Value>.self,
                                               value: transform(proxy))
                    }
                )
                .onPreferenceChange(CompatGeometryKey<Value>.self) { value in
                    guard let value, value != last else { return }
                    last = value
                    action(value)
                }
        }
    }
}

extension View {
    func compatOnGeometryChange<Value: Equatable>(
        for type: Value.Type,
        transform: @escaping (GeometryProxy) -> Value,
        action: @escaping (Value) -> Void
    ) -> some View {
        modifier(CompatOnGeometryChangeModifier(transform: transform, action: action))
    }

    /// scrollPosition(id:anchor:.top)（iOS 17+）：15 上单向 scrollTo，用户滚动不回写 focus。
    @ViewBuilder
    func compatScrollPosition<ID: Hashable>(id: Binding<ID?>) -> some View {
        if #available(iOS 17.0, *) {
            scrollPosition(id: id, anchor: .top)
        } else {
            ScrollViewReader { proxy in
                self.compatOnChange(of: id.wrappedValue) { _, new in
                    if let new {
                        withAnimation { proxy.scrollTo(new, anchor: .top) }
                    }
                }
            }
        }
    }
}

// MARK: - Scene.backgroundTask(.urlSession)（iOS 16+）

extension Scene {
    func compatBackgroundURLSessionTask() -> some Scene {
        // SceneBuilder 条件分支 iOS 16+，且无 AnyScene 类型擦除；后台 URLSession
        // 事件已由 AppDelegate handleEventsForBackgroundURLSession 接管（15.2 路径）。
        self
    }
}

extension View {
    @ViewBuilder
    func compatFontWeight(_ weight: Font.Weight) -> some View {
        if #available(iOS 16.0, *) {
            fontWeight(weight)
        } else {
            self
        }
    }
}


extension View {
    /// persistentSystemOverlays（iOS 16+）：15 上无等价，接受系统浮层。
    @ViewBuilder
    func compatPersistentSystemOverlaysHidden() -> some View {
        if #available(iOS 16.0, *) {
            persistentSystemOverlays(.hidden)
        } else {
            self
        }
    }

    /// onContinuousHover（iOS 16+）：15 上用 onHover 近似（只有进出，无连续位置）。
    @ViewBuilder
    func compatOnContinuousHover(_ action: @escaping (CGPoint) -> Void) -> some View {
        if #available(iOS 16.0, *) {
            onContinuousHover(coordinateSpace: .global) { phase in
                if case .active(let at) = phase { action(at) }
            }
        } else {
            self
        }
    }

    /// buttonRepeatBehavior（iOS 17+）：15 上无长按重复，接受。
    @ViewBuilder
    func compatButtonRepeatBehaviorEnabled() -> some View {
        if #available(iOS 17.0, *) {
            buttonRepeatBehavior(.enabled)
        } else {
            self
        }
    }

    /// accessibilityActions 里的条件 Remove（iOS 16+）：15 用 accessibilityAction(named:)。
    @ViewBuilder
    func compatAccessibilityRemoveAction(enabled: Bool, action: @escaping () -> Void) -> some View {
        if enabled {
            accessibilityAction(named: Text("Remove Server")) { action() }
        } else {
            self
        }
    }
}
