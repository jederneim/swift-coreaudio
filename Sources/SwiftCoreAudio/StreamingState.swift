// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import Darwin
import Synchronization

// Coordinates starting and stopping between a controlling thread and the I/O thread.
//
// Streaming is stopped from the I/O thread whenever possible:
//
// https://lists.apple.com/archives/coreaudio-api/2006/May/msg00101.html (dead)
// https://lists.apple.com/archives/list/coreaudio-api@lists.apple.com/thread/NOIHPPZ3IDKZ7YAVOUVYCWDRFHUBIGXC/
// > IOProc will not be called again once AudioDeviceStop() returns only if the call
// > is made from the IO thread.
// > If the call is made from any other thread, you can expect any number of calls to
// > your IOProc between you making the call and it actually stopping.
// > Normally this number will be quite small, but there are no guarantees about it.
//
// https://lists.apple.com/archives/coreaudio-api/2006/May/msg00108.html (dead)
// https://lists.apple.com/archives/list/coreaudio-api@lists.apple.com/thread/LH6XY6Z27K56PGO6V3MHCNJLGON6E3GH/
// > The best way to terminate audio streaming is to just have IOProc call
// > AudioDeviceStop() for itself.
// > This is exactly how AUHAL deals with stopping.
//
// https://developer.apple.com/forums/thread/117962?answerId=417750022#417750022
// > If you call AudioOutputUnitStop from the I/O thread then AudioDeviceStop is called
// > immediately. The I/O proc will not be called again. I believe the current I/O cycle's
// > buffer will be played; i.e. that the stop will actually take effect at the end of the
// > I/O cycle. (If I'm wrong, Jeff Moore will correct me...)
// > If you call AudioOutputUnitStop from another thread, then it will call AudioDeviceStop
// > and wait for a notification from the HAL that the hardware has actually stopped before
// > returning. In the interim, the I/O proc may continue to be called.
// > Thus AudioOutputUnitStop is always synchronous; on return, in the absence of an
// > exceptional condition, the I/O proc will not be called again.
struct StreamingState: ~Copyable, Sendable {
    private enum State: Int, AtomicRepresentable {
        case stopped
        case running
        case stopRequested
        // The I/O thread is stopping the device.
        case stopping
    }
    private let state: Atomic<State> = .init(.stopped)

    private static let pollingInterval: Duration = .milliseconds(10)

    var isStopped: Bool {
        return state.load(ordering: .acquiring) == .stopped
    }

    var isRunning: Bool {
        return state.load(ordering: .relaxed) == .running
    }

    // Called from the controlling thread.
    // Returns `false` without calling `startDevice` if streaming has not been stopped.
    func start(_ startDevice: () throws -> Void) rethrows -> Bool {
        guard isStopped else {
            return false
        }

        // Update the state before starting the device so that the first cycles are not dropped.
        state.store(.running, ordering: .releasing)
        do {
            try startDevice()
        } catch {
            state.store(.stopped, ordering: .releasing)
            throw error
        }
        return true
    }

    // Called from the controlling thread.
    // Returns `false` if the I/O thread did not respond before the timeout. In this case, it may
    // still be running.
    func stop(
        timeout: Duration,
        isDeviceRunning: () -> Bool,
        stopDevice: () -> Void
    ) -> Bool {
        // This fails if streaming has already stopped, or if an earlier call timed out.
        _ = exchange(.running, with: .stopRequested)

        let deadline = SuspendingClock.now + timeout
        while !isStopped {
            // The I/O thread never responds if the device is no longer running, for example,
            // because it was removed.
            let isDeviceRunning = isDeviceRunning()
            let isTimedOut = SuspendingClock.now >= deadline

            // This fails if the I/O thread has responded in the meantime.
            if !isDeviceRunning || isTimedOut, exchange(.stopRequested, with: .stopped) {
                stopDevice()
                return !isDeviceRunning
            }
            if isTimedOut {
                return isStopped
            }

            var interval = timespec(Self.pollingInterval)
            nanosleep(&interval, nil)
        }
        return true
    }

    // Called from the I/O thread at the beginning of every cycle.
    // Returns `false` if the cycle must be skipped.
    func shouldProcess(stopDevice: () -> Void) -> Bool {
        if state.load(ordering: .acquiring) == .running {
            return true
        }

        // Claim the request first. Otherwise, the controlling thread could give up waiting and
        // restart the device just before it is stopped here.
        if exchange(.stopRequested, with: .stopping) {
            stopDevice()
            state.store(.stopped, ordering: .releasing)
        }
        return false
    }

    private func exchange(_ expected: State, with desired: State) -> Bool {
        return state.compareExchange(
            expected: expected,
            desired: desired,
            ordering: .acquiringAndReleasing
        ).exchanged
    }
}
