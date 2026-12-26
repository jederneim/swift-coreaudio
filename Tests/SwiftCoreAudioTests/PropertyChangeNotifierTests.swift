// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio
import Synchronization
import Testing

@testable import SwiftCoreAudio

@Suite(.timeLimit(.minutes(1))) struct PropertyChangeNotifierTests {
    // Records the calls that would otherwise go to Core Audio.
    private final class Listeners: Sendable {
        enum Event: Equatable {
            case add(AudioObjectID)
            case remove(AudioObjectID)
        }

        private let _events: Mutex<[Event]> = .init([])
        var events: [Event] { _events.withLock { $0 } }

        func makeNotifier() -> PropertyChangeNotifier {
            return .init(
                addListener: { id in self._events.withLock { $0.append(.add(id)) } },
                removeListener: { id in self._events.withLock { $0.append(.remove(id)) } }
            )
        }

        func waitForEvents(count: Int) async throws {
            while events.count < count {
                try await Task.sleep(for: .milliseconds(1))
            }
        }
    }

    private static let nameAddress = PropertyAddress(kAudioObjectPropertyName)

    @Test func firstElementIsWildcard() async throws {
        let notifier = Listeners().makeNotifier()
        let stream = try await notifier.subscribe(to: 1)
        notifier.receive(Self.nameAddress, for: 1)

        var iterator = stream.makeAsyncIterator()
        #expect(await iterator.next() == .wildcard)
        #expect(await iterator.next() == Self.nameAddress)
    }

    @Test func changesAreDeliveredOnlyToSubscribersOfTheObject() async throws {
        let notifier = Listeners().makeNotifier()
        let streams = [
            try await notifier.subscribe(to: 1),
            try await notifier.subscribe(to: 1),
        ]
        let otherStream = try await notifier.subscribe(to: 2)
        let otherAddress = PropertyAddress(kAudioDevicePropertyStreams)
        notifier.receive(Self.nameAddress, for: 1)
        notifier.receive(otherAddress, for: 2)

        for stream in streams {
            var iterator = stream.makeAsyncIterator()
            _ = await iterator.next()
            #expect(await iterator.next() == Self.nameAddress)
        }
        var iterator = otherStream.makeAsyncIterator()
        _ = await iterator.next()
        #expect(await iterator.next() == otherAddress)
    }

    @Test func subscribersShareOneListener() async throws {
        let listeners = Listeners()
        let notifier = listeners.makeNotifier()
        var first: AsyncStream? = try await notifier.subscribe(to: 1)
        var second: AsyncStream? = try await notifier.subscribe(to: 1)
        #expect(listeners.events == [.add(1)])

        _ = first
        first = nil
        _ = second
        second = nil
        try await listeners.waitForEvents(count: 2)
        #expect(listeners.events == [.add(1), .remove(1)])
    }

    @Test func listenersStayBalancedWhenResubscribing() async throws {
        let listeners = Listeners()
        let notifier = listeners.makeNotifier()
        for _ in 0..<1000 {
            _ = try await notifier.subscribe(to: 1)
        }
        while listeners.events.last != .remove(1) {
            try await Task.sleep(for: .milliseconds(1))
        }

        // Additions and removals must alternate; the listener must never be added twice.
        for (i, event) in listeners.events.enumerated() {
            #expect(event == (i.isMultiple(of: 2) ? .add(1) : .remove(1)))
        }
    }

    @Test func failureToAddListenerIsReported() async throws {
        let notifier = PropertyChangeNotifier(
            addListener: { _ in throw AudioHardwareError(kAudioHardwareBadObjectError) },
            removeListener: { _ in Issue.record("no listener to remove") }
        )
        await #expect(throws: AudioHardwareError.self) {
            _ = try await notifier.subscribe(to: 1)
        }
    }
}
