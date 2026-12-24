// SPDX-License-Identifier: GPL-2.0-only
// iOS 15.2 回移植垫片：LabeledContent / ContentUnavailableView / Grid / AnyLayout /
// ViewThatFits / ImageRenderer。均为近似实现，视觉差异见回移植报告。

import SwiftUI
import UIKit

// MARK: - LabeledContent（iOS 16+）

struct CompatLabeledContent<Content: View>: View {
    private let title: String
    private let content: Content

    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(LocalizedStringKey(title))
            Spacer(minLength: 8)
            content
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
    }
}

extension CompatLabeledContent where Content == Text {
    init(_ title: String, value: String) {
        self.init(title) { Text(verbatim: value) }
    }
}

// MARK: - ContentUnavailableView（iOS 17+）

struct CompatContentUnavailableView: View {
    private let label: AnyView
    private let description: AnyView
    private let actions: AnyView

    init<Label: View, Description: View, Actions: View>(
        @ViewBuilder label: () -> Label,
        @ViewBuilder description: () -> Description,
        @ViewBuilder actions: () -> Actions
    ) {
        self.label = AnyView(label())
        self.description = AnyView(description())
        self.actions = AnyView(actions())
    }

    static func search(text: String) -> some View {
        VStack(spacing: 12) {
            Label("No Results", systemImage: "magnifyingglass")
                .font(.title3.weight(.semibold))
            Text("No results for \"\(text)\".")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }

    var body: some View {
        VStack(spacing: 12) {
            label
                .font(.title3.weight(.semibold))
            description
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            actions
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding()
    }
}

// MARK: - Grid / GridRow（iOS 16+）：VStack/HStack 近似，列宽不对齐

struct CompatGrid<Content: View>: View {
    private let alignment: HorizontalAlignment
    private let verticalSpacing: CGFloat?
    private let content: Content

    init(alignment: HorizontalAlignment = .center,
         horizontalSpacing: CGFloat? = nil,
         verticalSpacing: CGFloat? = nil,
         @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.verticalSpacing = verticalSpacing
        self.content = content()
    }

    var body: some View {
        VStack(alignment: alignment, spacing: verticalSpacing) { content }
    }
}

struct CompatGridRow<Content: View>: View {
    private let alignment: VerticalAlignment
    private let content: Content

    init(alignment: VerticalAlignment = .center, @ViewBuilder content: () -> Content) {
        self.alignment = alignment
        self.content = content()
    }

    var body: some View {
        HStack(alignment: alignment, spacing: 12) { content }
    }
}

// MARK: - AnyLayout + HStackLayout/VStackLayout（iOS 16+）

struct CompatAnyLayout {
    enum Kind {
        case vertical
        case horizontal
    }

    let kind: Kind
    let spacing: CGFloat

    static func vertical(spacing: CGFloat) -> CompatAnyLayout {
        CompatAnyLayout(kind: .vertical, spacing: spacing)
    }

    static func horizontal(spacing: CGFloat) -> CompatAnyLayout {
        CompatAnyLayout(kind: .horizontal, spacing: spacing)
    }

    @ViewBuilder
    func callAsFunction<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if kind == .vertical {
            VStack(alignment: .leading, spacing: spacing) { content() }
        } else {
            HStack(spacing: spacing) { content() }
        }
    }
}

// MARK: - ViewThatFits（iOS 16+）
// 15 上用 Mirror 拆 TupleView 候选、PreferenceKey 量尺寸，选第一个放得下的；
// 量测完成前先显示第一个候选，可能闪一帧。候选必须是直接子视图（本 app 4 处皆是）。

private struct CompatCandidateSizesKey: PreferenceKey {
    static var defaultValue: [Int: CGSize] { [:] }

    static func reduce(value: inout [Int: CGSize], nextValue: () -> [Int: CGSize]) {
        value.merge(nextValue()) { _, new in new }
    }
}

struct CompatViewThatFits<Content: View>: View {
    private let axis: Axis.Set
    private let content: Content
    @State private var sizes: [Int: CGSize] = [:]
    @State private var container: CGSize = .zero

    init(in axis: Axis.Set = [.horizontal, .vertical], @ViewBuilder content: () -> Content) {
        self.axis = axis
        self.content = content()
    }

    private var candidates: [AnyView] {
        var result: [AnyView] = []
        func collect(_ value: Any) {
            // TupleView 本身也是 View，必须先拆它存的元组，否则整组会被当成一个候选。
            if String(describing: type(of: value)).hasPrefix("TupleView") {
                for child in Mirror(reflecting: value).children {
                    collect(child.value)
                }
                return
            }
            if let view = value as? any View {
                result.append(AnyView(view))
                return
            }
            for child in Mirror(reflecting: value).children {
                collect(child.value)
            }
        }
        collect(content)
        return result.isEmpty ? [AnyView(content)] : result
    }

    private var chosenIndex: Int {
        let candidates = candidates
        guard container != .zero, sizes.count >= candidates.count else { return 0 }
        for index in candidates.indices {
            guard let size = sizes[index] else { continue }
            let fitsWidth = !axis.contains(.horizontal) || size.width <= container.width + 0.5
            let fitsHeight = !axis.contains(.vertical) || size.height <= container.height + 0.5
            if fitsWidth && fitsHeight {
                return index
            }
        }
        return candidates.count - 1
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            ViewThatFits(in: axis) { content }
        } else {
            let candidates = candidates
            candidates[chosenIndex]
                .background(
                    GeometryReader { proxy in
                        Color.clear
                            .onAppear { container = proxy.size }
                            .compatOnChange(of: proxy.size) { _, new in container = new }
                    }
                )
                .background(
                    ZStack {
                        ForEach(candidates.indices, id: \.self) { index in
                            candidates[index]
                                .fixedSize()
                                .hidden()
                                .background(
                                    GeometryReader { proxy in
                                        Color.clear.preference(key: CompatCandidateSizesKey.self,
                                                               value: [index: proxy.size])
                                    }
                                )
                        }
                    }
                    .frame(width: 0, height: 0)
                    .clipped()
                )
                .onPreferenceChange(CompatCandidateSizesKey.self) { sizes = $0 }
        }
    }
}

// MARK: - ImageRenderer（iOS 16+）

struct CompatImageRenderer<Content: View> {
    let content: Content
    var scale: CGFloat = 1

    init(content: Content) {
        self.content = content
    }

    @MainActor
    var uiImage: UIImage? {
        if #available(iOS 16.0, *) {
            let renderer = ImageRenderer(content: content)
            renderer.scale = scale
            return renderer.uiImage
        }
        let host = UIHostingController(rootView: content)
        host.view.backgroundColor = .clear
        let size = host.sizeThatFits(in: CGSize(width: 10_000, height: 10_000))
        guard size.width > 0, size.height > 0 else { return nil }
        host.view.bounds = CGRect(origin: .zero, size: size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
        }
    }
}
