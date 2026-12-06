// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio
import Synchronization

// Bridging helpers
extension ClosedRange<Int> {
    init?(audioValueRange: AudioValueRange) {
        guard audioValueRange.mMinimum <= audioValueRange.mMaximum else {
            return nil
        }
        guard
            audioValueRange.mMinimum <= Float64(Int.max) &&
            audioValueRange.mMaximum >= Float64(Int.min)
        else {
            return nil
        }

        let minimum = Int(exactly: audioValueRange.mMinimum.rounded(.up)) ?? Int.min
        let maximum = Int(exactly: audioValueRange.mMaximum.rounded(.down)) ?? Int.max
        guard minimum <= maximum else {
            return nil
        }

        self = minimum...maximum
    }

    func clampedToPositive() -> ClosedRange<Int>? {
        guard self.upperBound >= 1 else {
            return nil
        }
        return self.clamped(to: 1...Int.max)
    }
}

// Property change notifications
public enum AudioObject {
    // Although this struct should be internal, it must be public because
    // `AsyncCompactMapSequence` includes it in its generic parameter list.
    public struct Notification: Sendable, Equatable, Hashable {
        let address: AudioObjectPropertyAddress
    }

    // An actor cannot be used here because CoreAudio cannot `await`.
    private final class Notifier {
        // However, requests from clients still need to be serialized.
        actor Queue {
            func notifications(for id: AudioObjectID) throws -> AsyncStream<Notification> {
                return try shared.notifications(for: id)
            }

            func onTermination(for id: AudioObjectID) {
                shared.onTermination(for: id)
            }
        }
        static let queue: Queue = .init()

        // See SE-0468 (available only on macOS 26.0 or later).
        private final class ContinuationBox: Sendable, Hashable {
            typealias Continuation = AsyncStream<Notification>.Continuation

            let continuation: Continuation

            init(_ continuation: Continuation) {
                self.continuation = continuation
            }

            static func == (_ lhs: ContinuationBox, _ rhs: ContinuationBox) -> Bool {
                return lhs === rhs
            }

            func hash(into hasher: inout Hasher) {
                hasher.combine(ObjectIdentifier(self))
            }

            var onTermination: (@Sendable (Continuation.Termination) -> Void)? {
                get {
                    return continuation.onTermination
                }
                set {
                    continuation.onTermination = newValue
                }
            }

            @discardableResult
            func yield(_ value: sending Notification) -> Continuation.YieldResult {
                return continuation.yield(value)
            }
        }
        private typealias Continuation = ContinuationBox

        private struct Registry {
            private var registry: [AudioObjectID: Set<Continuation>] = .init()

            mutating func register(_ continuation: Continuation, for id: AudioObjectID) {
                registry[id, default: []].insert(continuation)
            }

            mutating func unregister(_ continuation: Continuation, for id: AudioObjectID) {
                guard registry[id] != nil else {
                    assertionFailure()
                    return
                }

                registry[id]!.remove(continuation)
                if registry[id]!.isEmpty {
                    registry.removeValue(forKey: id)
                }
            }

            subscript(_ id: AudioObjectID) -> Set<Continuation>? {
                get {
                    return registry[id]
                }
            }
        }
        private let registry: Mutex<Registry>

        // https://lists.apple.com/archives/coreaudio-api/2006/May/msg00119.html (dead)
        // https://lists.apple.com/archives/list/coreaudio-api@lists.apple.com/thread/DAIKLIBXDHNRHVLJRHMCEO25S7ZDW6LB/
        // Property listeners may be called even after they have been removed.
        // Therefore, a single global listener receives all events on behalf of the rest of the app.
        nonisolated(unsafe) private static let shared = Notifier()

        private init() {
            self.registry = .init(.init())
        }

        private static let wildcardAddress = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertySelectorWildcard,
            mScope: kAudioObjectPropertyScopeWildcard,
            mElement: kAudioObjectPropertyElementWildcard
        )

        private func notifications(for id: AudioObjectID) throws -> AsyncStream<Notification> {
            // Because requests are serialized, no lock is needed to watch/unwatch.
            let isEmpty = registry.withLock { $0[id] == nil }
            if isEmpty {
                try Self.watch(id, on: Self.wildcardAddress)
            }

            return .init {
                let continuation = Continuation($0)

                continuation.onTermination = { _ in
                    Self.shared.registry.withLock {
                        $0.unregister(continuation, for: id)
                    }

                    Task {
                        await Self.queue.onTermination(for: id)
                    }
                }

                // Initial notification
                let notification = Notification(
                    address: Self.wildcardAddress
                )
                continuation.yield(notification)

                registry.withLock {
                    $0.register(continuation, for: id)
                }
            }
        }

        // Called from `onTermination`.
        private func onTermination(for id: AudioObjectID) {
            // Because requests are serialized, no lock is needed to watch/unwatch.
            let isEmpty = registry.withLock { $0[id] == nil }
            if isEmpty {
                Self.unwatch(id, on: Self.wildcardAddress)
            }
        }

        // Called from CoreAudio.
        private func onReceive(_ address: AudioObjectPropertyAddress, for id: AudioObjectID) {
            let list = registry.withLock { $0[id] } // Take a snapshot.
            guard let list else {
                return
            }

            // Continuations registered after the snapshot miss this event because they were not
            // registered when the event occurred.
            // Continuations unregistered after the snapshot simply do nothing, which is safe.
            let notification = Notification(address: address)
            for continuation in list {
                continuation.yield(notification)
            }
        }

        private static func watch(_ id: AudioObjectID, on address: AudioObjectPropertyAddress) throws {
            var address = address
            let status = AudioObjectAddPropertyListener(
                id,
                &address,
                propertyListener,
                nil
            )
            guard status == kAudioHardwareNoError else {
                throw AudioHardwareError(status)
            }
        }

        private static func unwatch(_ id: AudioObjectID, on address: AudioObjectPropertyAddress) {
            var address = address
            AudioObjectRemovePropertyListener(
                id,
                &address,
                propertyListener,
                nil
            )
            // `AudioObjectRemovePropertyListener()` fails if the device has been removed.
            // > AudioObjectRemovePropertyListener: no object with given ID XXX
        }

        private static let propertyListener: AudioObjectPropertyListenerProc = {
            @Sendable
            (
                _ inObjectID: AudioObjectID,
                _ inNumberAddresses: UInt32,
                _ inAddresses: UnsafePointer<AudioObjectPropertyAddress>,
                _ inClientData: UnsafeMutableRawPointer?
            ) -> OSStatus in
            for i in 0..<Int(inNumberAddresses) {
                shared.onReceive(inAddresses[i], for: inObjectID)
            }

            return noErr
        }
    }

    static func notifications(for id: AudioObjectID) async throws -> AsyncStream<Notification> {
        return try await Notifier.queue.notifications(for: id)
    }
}
