// SPDX-License-Identifier: GPL-2.0-only
// iOS 15.2 回移植垫片：NavigationStack / path 型导航 / navigationDestination。
// 16+ 走系统 NavigationStack；15 走 NavigationView(.stack) + 隐藏 NavigationLink 链。
// 已知差异：15 上 path 程序化多级 append 靠逐级 push，动画与返回手势与 16+ 不同，需真机走一遍。

import SwiftUI

struct CompatNavigationStack<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack { content }
        } else {
            NavigationView { content }
                .navigationViewStyle(.stack)
        }
    }
}

struct CompatPathNavigationStack<Route: Hashable, Root: View, Destination: View>: View {
    @Binding private var path: [Route]
    private let root: () -> Root
    private let destination: (Route) -> Destination

    init(path: Binding<[Route]>,
         @ViewBuilder root: @escaping () -> Root,
         @ViewBuilder destination: @escaping (Route) -> Destination) {
        _path = path
        self.root = root
        self.destination = destination
    }

    var body: some View {
        if #available(iOS 16.0, *) {
            NavigationStack(path: $path) {
                root()
                    .navigationDestination(for: Route.self) { destination($0) }
            }
        } else {
            NavigationView {
                CompatPathNavigationLevel(path: $path, level: 0, root: root, destination: destination)
            }
            .navigationViewStyle(.stack)
        }
    }
}

private struct CompatPathNavigationLevel<Route: Hashable, Root: View, Destination: View>: View {
    @Binding var path: [Route]
    let level: Int
    let root: () -> Root
    let destination: (Route) -> Destination

    private var nextLevelActive: Binding<Bool> {
        Binding(
            get: { path.count > level },
            set: { active in
                // pop 回写：截断到本级。push 只由 path.append 驱动，不在此处理。
                guard !active, path.count > level else { return }
                path.removeSubrange(level...)
            })
    }

    var body: some View {
        ZStack {
            if level == 0 {
                root()
            } else if path.indices.contains(level - 1) {
                destination(path[level - 1])
            }
            NavigationLink(
                destination: CompatPathNavigationLevel(path: $path, level: level + 1,
                                                       root: root, destination: destination),
                isActive: nextLevelActive
            ) {
                EmptyView()
            }
            .hidden()
        }
    }
}

extension View {
    /// navigationDestination(isPresented:)（iOS 16+）的替身。
    @ViewBuilder
    func compatNavigationDestination<Destination: View>(
        isPresented: Binding<Bool>,
        @ViewBuilder destination: @escaping () -> Destination
    ) -> some View {
        if #available(iOS 16.0, *) {
            navigationDestination(isPresented: isPresented, destination: destination)
        } else {
            background(
                NavigationLink(isActive: isPresented, destination: destination) {
                    EmptyView()
                }
                .hidden()
            )
        }
    }

    /// navigationDestination(item:)（iOS 16+）的替身。
    @ViewBuilder
    func compatNavigationDestination<Item: Identifiable & Hashable, Destination: View>(
        item: Binding<Item?>,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View where Item.ID: Hashable {
        if #available(iOS 16.0, *) {
            navigationDestination(item: item, destination: destination)
        } else {
            compatNavigationDestination(isPresented: Binding(
                get: { item.wrappedValue != nil },
                set: { if !$0 { item.wrappedValue = nil } }
            )) {
                if let value = item.wrappedValue {
                    destination(value).id(value.id)
                }
            }
        }
    }
}
