// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import Synchronization
import Testing

@testable import SwiftCoreAudio

@Suite(.timeLimit(.minutes(1))) struct StreamingStateTests {
    private struct StartError: Error {}

    // Shares noncopyable values between threads, and hides them from `#expect`, which supports only
    // copyable values.
    private final class Shared: Sendable {
        private let state: StreamingState = .init()
        let isDeviceRunning: Atomic<Bool> = .init(false)
        let stopCount: Atomic<Int> = .init(0)

        var isStopped: Bool { state.isStopped }
        var isRunning: Bool { state.isRunning }

        func start(_ startDevice: () throws -> Void) rethrows -> Bool {
            return try state.start(startDevice)
        }

        func shouldProcess(stopDevice: () -> Void) -> Bool {
            return state.shouldProcess(stopDevice: stopDevice)
        }

        func startDevice() {
            isDeviceRunning.store(true, ordering: .sequentiallyConsistent)
        }

        func stopDevice() {
            stopCount.add(1, ordering: .sequentiallyConsistent)
            isDeviceRunning.store(false, ordering: .sequentiallyConsistent)
        }

        func stop(timeout: Duration = .seconds(30)) -> Bool {
            return state.stop(
                timeout: timeout,
                isDeviceRunning: { isDeviceRunning.load(ordering: .sequentiallyConsistent) },
                stopDevice: stopDevice
            )
        }
    }

    @Test func cyclesAreProcessedOnlyWhileRunning() {
        let shared = Shared()
        #expect(!shared.shouldProcess { Issue.record("not running") })

        #expect(shared.start(shared.startDevice))
        #expect(shared.isRunning)
        #expect(shared.shouldProcess { Issue.record("no stop requested") })
    }

    @Test func startingTwiceFails() {
        let shared = Shared()
        #expect(shared.start(shared.startDevice))
        #expect(!shared.start { Issue.record("already running") })
        #expect(shared.isRunning)
    }

    @Test func failureToStartLeavesStateStopped() {
        let shared = Shared()
        #expect(throws: StartError.self) {
            _ = try shared.start { throw StartError() }
        }
        #expect(shared.isStopped)
    }

    @Test func stoppingWithoutStartingDoesNothing() {
        let shared = Shared()
        #expect(shared.stop())
        #expect(shared.stopCount.load(ordering: .relaxed) == 0)
    }

    @Test func deviceThatStoppedByItselfIsStoppedByCaller() {
        let shared = Shared()
        #expect(shared.start(shared.startDevice))
        shared.isDeviceRunning.store(false, ordering: .relaxed)

        #expect(shared.stop())
        #expect(shared.isStopped)
        #expect(shared.stopCount.load(ordering: .relaxed) == 1)
    }

    @Test func unresponsiveDeviceIsReported() {
        let shared = Shared()
        #expect(shared.start(shared.startDevice))

        #expect(!shared.stop(timeout: .milliseconds(30)))
        #expect(shared.isStopped)
        #expect(shared.stopCount.load(ordering: .relaxed) == 1)
        #expect(!shared.shouldProcess { Issue.record("already stopped") })
    }

    @Test func ioThreadStopsDeviceExactlyOncePerRequest() async {
        let shared = Shared()
        let isFinished = Atomic(false)
        let iterationCount = 100

        await withTaskGroup { group in
            group.addTask {
                while !isFinished.load(ordering: .acquiring) {
                    if shared.isDeviceRunning.load(ordering: .sequentiallyConsistent) {
                        _ = shared.shouldProcess(stopDevice: shared.stopDevice)
                    }
                    await Task.yield()
                }
            }
            group.addTask {
                for _ in 0..<iterationCount {
                    #expect(shared.start(shared.startDevice))
                    #expect(shared.stop())
                    #expect(shared.isStopped)
                }
                isFinished.store(true, ordering: .releasing)
            }
        }
        #expect(shared.stopCount.load(ordering: .relaxed) == iterationCount)
    }
}
