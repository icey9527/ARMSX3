// SPDX-License-Identifier: GPL-2.0-only
// iOS 15.2 回移植垫片：Duration / ContinuousClock / OSAllocatedUnfairLock / 公告。
// 部署目标 15.2，新 SDK 编译；16+ 尽量走系统 API，15 走等价实现。

import Combine
import Foundation
import UIKit

/// Swift.Duration（iOS 16+）的替身。只覆盖本 app 用到的 seconds/milliseconds 与比较/加减。
struct CompatDuration: Equatable, Comparable, Sendable {
    var interval: TimeInterval

    init(interval: TimeInterval) {
        self.interval = interval
    }

    static func seconds<T: BinaryFloatingPoint>(_ value: T) -> CompatDuration {
        CompatDuration(interval: TimeInterval(value))
    }

    static func seconds<T: BinaryInteger>(_ value: T) -> CompatDuration {
        CompatDuration(interval: TimeInterval(value))
    }

    static func milliseconds<T: BinaryFloatingPoint>(_ value: T) -> CompatDuration {
        CompatDuration(interval: TimeInterval(value) / 1_000)
    }

    static func milliseconds<T: BinaryInteger>(_ value: T) -> CompatDuration {
        CompatDuration(interval: TimeInterval(value) / 1_000)
    }

    static func < (lhs: CompatDuration, rhs: CompatDuration) -> Bool {
        lhs.interval < rhs.interval
    }

    static func + (lhs: CompatDuration, rhs: CompatDuration) -> CompatDuration {
        CompatDuration(interval: lhs.interval + rhs.interval)
    }

    static func - (lhs: CompatDuration, rhs: CompatDuration) -> CompatDuration {
        CompatDuration(interval: lhs.interval - rhs.interval)
    }
}

/// ContinuousClock.Instant（iOS 16+）的替身：单调时钟，不含设备睡眠时间。
struct CompatInstant: Equatable, Comparable, Sendable {
    var uptimeNanoseconds: UInt64

    static var now: CompatInstant {
        CompatInstant(uptimeNanoseconds: DispatchTime.now().uptimeNanoseconds)
    }

    static func < (lhs: CompatInstant, rhs: CompatInstant) -> Bool {
        lhs.uptimeNanoseconds < rhs.uptimeNanoseconds
    }

    static func + (lhs: CompatInstant, rhs: CompatDuration) -> CompatInstant {
        let delta = Int64((rhs.interval * 1_000_000_000).rounded())
        let value = Int64(clamping: lhs.uptimeNanoseconds) + delta
        return CompatInstant(uptimeNanoseconds: UInt64(max(0, value)))
    }

    static func - (lhs: CompatInstant, rhs: CompatInstant) -> CompatDuration {
        let delta = Int64(clamping: lhs.uptimeNanoseconds) - Int64(clamping: rhs.uptimeNanoseconds)
        return CompatDuration(interval: TimeInterval(delta) / 1_000_000_000)
    }
}

/// Task.sleep(for: Duration)（iOS 16+）的替身。
func sleepCompat(for duration: CompatDuration) async throws {
    let nanoseconds = duration.interval * 1_000_000_000
    guard nanoseconds > 0 else {
        try Task.checkCancellation()
        return
    }
    try await Task.sleep(nanoseconds: UInt64(min(nanoseconds, TimeInterval(UInt64.max))))
}

/// Task.sleep(until:clock:)（iOS 16+）的替身。
func sleepCompat(until deadline: CompatInstant) async throws {
    let remaining = deadline - CompatInstant.now
    try await sleepCompat(for: remaining)
}

/// OSAllocatedUnfairLock（iOS 16+）的替身：NSLock 串行化状态访问。
final class CompatLock<State>: @unchecked Sendable {
    private let lock = NSLock()
    private var state: State

    init(initialState: State) {
        state = initialState
    }

    @discardableResult
    func withLock<Result>(_ body: (inout State) throws -> Result) rethrows -> Result {
        lock.lock()
        defer { lock.unlock() }
        return try body(&state)
    }
}

/// AccessibilityNotification.Announcement（iOS 17+）的替身。
func compatAccessibilityAnnouncement(_ text: String) {
    if #available(iOS 17.0, *) {
        AccessibilityNotification.Announcement(text).post()
    } else {
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}

/// 订阅一组 objectWillChange（原 withObservationTracking 的粗粒度替代）。
/// objectWillChange 在赋值前发出，回调里用 Task 跳一拍即可读到新值。
func compatObservePublishers(_ publishers: [ObservableObjectPublisher],
                             onChange: @escaping () -> Void) -> [AnyCancellable] {
    publishers.map { publisher in
        publisher.sink { _ in onChange() }
    }
}
