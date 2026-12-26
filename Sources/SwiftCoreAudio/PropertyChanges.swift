// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio
import Synchronization

extension AudioHardwareObject {
    /// Returns a stream of the addresses of properties that have changed on this object.
    ///
    /// The first element is always `AudioObjectPropertyAddress.wildcard`. It is delivered once
    /// the subscription is active, so reading the current state in response to it, and again in
    /// response to later elements, does not miss any changes.
    ///
    /// Core Audio may report an address even if the value has not actually changed.
    ///
    /// The stream does not finish by itself, even if the object disappears. For a device, watch
    /// for `kAudioDevicePropertyDeviceIsAlive`. Cancel the consuming task or discard the stream to
    /// unsubscribe.
    public func propertyChanges() async throws -> AsyncStream<AudioObjectPropertyAddress> {
        return try await PropertyChangeNotifier.shared.subscribe(to: id)
    }
}

extension AudioObjectPropertyAddress {
    /// The address that matches every property.
    public static let wildcard = AudioObjectPropertyAddress(
        mSelector: kAudioObjectPropertySelectorWildcard,
        mScope: kAudioObjectPropertyScopeWildcard,
        mElement: kAudioObjectPropertyElementWildcard
    )
}

// Subscriptions are serialized by the actor, but Core Audio cannot `await`, so `receive()` is
// nonisolated and the registry is protected by a mutex.
actor PropertyChangeNotifier {
    typealias Element = AudioObjectPropertyAddress
    private typealias Continuation = AsyncStream<Element>.Continuation

    // https://lists.apple.com/archives/coreaudio-api/2006/May/msg00119.html (dead)
    // https://lists.apple.com/archives/list/coreaudio-api@lists.apple.com/thread/DAIKLIBXDHNRHVLJRHMCEO25S7ZDW6LB/
    // Property listeners may be called even after they have been removed.
    // Therefore, a single global listener receives all events on behalf of the rest of the app.
    static let shared = PropertyChangeNotifier(
        addListener: { id in
            var address = AudioObjectPropertyAddress.wildcard
            let status = AudioObjectAddPropertyListener(id, &address, propertyListener, nil)
            guard status == kAudioHardwareNoError else {
                throw AudioHardwareError(status)
            }
        },
        removeListener: { id in
            var address = AudioObjectPropertyAddress.wildcard
            // This fails if the device has been removed.
            // > AudioObjectRemovePropertyListener: no object with given ID XXX
            AudioObjectRemovePropertyListener(id, &address, propertyListener, nil)
        }
    )

    private static let propertyListener: AudioObjectPropertyListenerProc = {
        (id, addressCount, addresses, _) in
        for i in 0..<Int(addressCount) {
            shared.receive(addresses[i], for: id)
        }
        return noErr
    }

    private let addListener: @Sendable (AudioObjectID) throws -> Void
    private let removeListener: @Sendable (AudioObjectID) -> Void

    // This is tracked separately from `registry` because a continuation is unregistered before
    // its listener is removed. A new subscription may arrive in between.
    private var listenedIDs: Set<AudioObjectID> = []
    private nonisolated let registry: Mutex<[AudioObjectID: Set<Continuation>]> = .init([:])

    init(
        addListener: @escaping @Sendable (AudioObjectID) throws -> Void,
        removeListener: @escaping @Sendable (AudioObjectID) -> Void
    ) {
        self.addListener = addListener
        self.removeListener = removeListener
    }

    func subscribe(to id: AudioObjectID) throws -> AsyncStream<Element> {
        if !listenedIDs.contains(id) {
            try addListener(id)
            listenedIDs.insert(id)
        }

        let (stream, continuation) = AsyncStream.makeStream(of: Element.self)
        continuation.onTermination = { _ in
            self.unregister(continuation, for: id)
            Task {
                await self.removeListenerIfUnused(for: id)
            }
        }

        // Yield before registering so that this is always the first element.
        // No changes are lost because the caller has not received the stream yet.
        continuation.yield(.wildcard)
        registry.withLock {
            _ = $0[id, default: []].insert(continuation)
        }
        return stream
    }

    // Called from Core Audio.
    nonisolated func receive(_ address: Element, for id: AudioObjectID) {
        // Take a snapshot so that the lock is not held while yielding.
        // Continuations terminated after the snapshot simply do nothing, which is safe.
        let continuations = registry.withLock { $0[id] } ?? []
        for continuation in continuations {
            continuation.yield(address)
        }
    }

    private nonisolated func unregister(_ continuation: Continuation, for id: AudioObjectID) {
        registry.withLock {
            $0[id]?.remove(continuation)
            if $0[id]?.isEmpty == true {
                $0[id] = nil
            }
        }
    }

    private func removeListenerIfUnused(for id: AudioObjectID) {
        let isUnused = registry.withLock { $0[id] == nil }
        if isUnused, listenedIDs.remove(id) != nil {
            removeListener(id)
        }
    }
}
