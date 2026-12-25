// SPDX-License-Identifier: GPL-2.0-only
// iOS 15.2 回移植垫片：NavigationStack / path 型导航 / navigationDestination。
// 16+ 走系统 NavigationStack；15 走 NavigationView(.stack) + 只渲染当前一级（无 NavigationLink 链）。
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
            // iOS 15 彻底不用 NavigationLink 链：隐藏 link 的 destination 被急切求值，
            // 条件 EmptyView 也止不住递归（compat.3 实机 497 层栈溢出，UUID 已核对为本包）。
            // 只渲染当前一级，返回按钮截断 path；无 push 动画，换确定性。
            NavigationView {
                Group {
                    if let last = path.last {
                        destination(last)
                    } else {
                        root()
                    }
                }
                .navigationBarBackButtonHidden(!path.isEmpty)
                .navigationBarItems(leading: Group {
                    if !path.isEmpty {
                        Button {
                            path.removeLast()
                        } label: {
                            Label("Back", systemImage: "chevron.left")
                        }
                    }
                })
            }
            .navigationViewStyle(.stack)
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
    func compatNavigationDestination<Item: Hashable, Destination: View>(
        item: Binding<Item?>,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View {
        if #available(iOS 17.0, *) {
            navigationDestination(item: item, destination: destination)
        } else {
            compatNavigationDestination(isPresented: Binding(
                get: { item.wrappedValue != nil },
                set: { if !$0 { item.wrappedValue = nil } }
            )) {
                if let value = item.wrappedValue {
                    destination(value).id(value)
                }
            }
        }
    }
}
