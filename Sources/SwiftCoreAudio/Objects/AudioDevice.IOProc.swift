// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio
import Synchronization

extension AudioDevice {
    // Factory method
    public func createIOProc(_ callback: @escaping IOProc.Callback) throws -> IOProc {
        return try IOProc(self, callback)
    }

    public final class IOProc {
        public typealias Callback =
            @Sendable (
                _ now: UnsafePointer<AudioTimeStamp>,
                _ inputBuffers: UnsafeBufferPointer<AudioBuffer>,
                _ inputTime: UnsafePointer<AudioTimeStamp>,
                _ outputBuffers: UnsafeMutableBufferPointer<AudioBuffer>,
                _ outputTime: UnsafePointer<AudioTimeStamp>
            ) -> Void

        private let device: AudioDevice
        private let callback: Callback
        // Implicitly unwrapped for two-phase initialization.
        // TODO: Use `Context`.
        private var procID: AudioDeviceIOProcID!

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
        private enum State: Int, AtomicRepresentable {
            case stopped
            case running
            case stopRequested
        }
        private let state: Atomic<State>

        fileprivate init(_ device: AudioDevice, _ callback: @escaping Callback) throws {
            self.device = device
            self.callback = callback
            self.state = .init(.stopped)

            // Because `createIOProcID()` requires `self`, initialization must first be
            // completed without `procID`.
            self.procID = nil

            // Then, create `procID`.
            self.procID = try device.createIOProcID(for: self)
        }

        deinit {
            if isRunning {
                assertionFailure()
                stop()
            }

            device.destroyIOProcID(procID)
        }

        // This property is not thread-safe.
        public var isRunning: Bool {
            state.load(ordering: .relaxed) == .running
        }

        // This method is not thread-safe.
        public func start() throws {
            guard state.load(ordering: .relaxed) == .stopped else {
                throw AudioHardwareError(kAudioHardwareIllegalOperationError)
            }

            do {
                // Update `state` before calling `device.startStreaming` so that `_proc` does not
                // mistakenly drop callbacks.
                state.store(.running, ordering: .releasing)
                try device.startStreaming(procID)
            } catch {
                state.store(.stopped, ordering: .relaxed)
                throw error
            }
        }

        // This method is not thread-safe.
        public func stop() {
            guard state.load(ordering: .relaxed) != .stopped else {
                return
            }
            state.store(.stopRequested, ordering: .releasing)

            // Streaming usually stops very soon, so async/await is avoided here.
            // 100ms > 1 / 44100Hz * 4096
            var rqt = timespec(.milliseconds(100))

            let sampleRate = actualSampleRate ?? nominalSampleRate ?? minimumSampleRate
            let bufferSize = bufferSize ?? 4096
            let interval = (1.0 / sampleRate) * Double(bufferSize)
            let timeout = max(10, (interval * 100).rounded(.up))

            let initialTime = SuspendingClock.now
            while state.load(ordering: .acquiring) != .stopped {
                if !maybeDeviceRunning {
                    // Check again, because this is an atomic operation, not a lock.
                    // The I/O thread may have stopped I/O shortly after the last check.
                    if state.load(ordering: .acquiring) != .stopped {
                        // This is reached, for example, when the device is removed during
                        // streaming.
                        state.store(.stopped, ordering: .releasing)
                        device.stopStreaming(procID)
                    }
                    break
                }

                let elapsedTime = SuspendingClock.now - initialTime
                if elapsedTime > .seconds(timeout) {
                    state.store(.stopped, ordering: .releasing)
                    device.stopStreaming(procID)

                    // TODO: Send it to a graveyard to avoid use-after-free.
                    break
                }

                nanosleep(&rqt, nil)
            }
        }

        // Returns `true` if a stop has been requested or streaming has already stopped.
        private func stopFromAudioThreadIfStopRequested() -> Bool {
            let state = state.load(ordering: .acquiring)

            if state == .running {
                return false
            }

            if state == .stopRequested {
                device.stopStreaming(procID)
                self.state.store(.stopped, ordering: .releasing)
            }
            return true
        }

        fileprivate func _proc(
            _ inDevice: AudioObjectID,
            _ inNow: UnsafePointer<AudioTimeStamp>,
            _ inInputData: UnsafePointer<AudioBufferList>,
            _ inInputTime: UnsafePointer<AudioTimeStamp>,
            _ outOutputData: UnsafeMutablePointer<AudioBufferList>,
            _ inOutputTime: UnsafePointer<AudioTimeStamp>
        ) {
            guard inDevice == device.id else {
                assertionFailure()
                return
            }

            if stopFromAudioThreadIfStopRequested() {
                return
            }

            // For some reason, there is no immutable version of
            // `UnsafeMutableAudioBufferListPointer`.
            let inputBuffers = UnsafeBufferPointer<AudioBuffer>(
                start: inInputData.pointer(to: \.mBuffers),
                count: Int(inInputData.pointee.mNumberBuffers)
            )
            let outputBuffers = UnsafeMutableBufferPointer<AudioBuffer>(
                start: outOutputData.pointer(to: \.mBuffers),
                count: Int(outOutputData.pointee.mNumberBuffers)
            )

            callback(inNow, inputBuffers, inInputTime, outputBuffers, inOutputTime)
        }

        private var actualSampleRate: Double? {
            let sampleRate = try? device.actualSampleRate
            if let sampleRate {
                guard sampleRate != 0 else {
                    return nil
                }
            }
            return sampleRate
        }

        private var nominalSampleRate: Double? {
            return (try? device.nominalSampleRate)?.rawValue
        }

        private var minimumSampleRate: Double {
            return AudioSampleRate.min.rawValue
        }

        private var bufferSize: Int? {
            let bufferSize = try? device.bufferSize
            if let bufferSize {
                guard bufferSize != 0 else {
                    return nil
                }
            }
            return bufferSize
        }

        private var maybeDeviceRunning: Bool {
            let isRunning = try? device.isRunning
            guard let isRunning else {
                return true
            }
            return isRunning
        }
    }
}

extension AudioDevice {
    fileprivate func createIOProcID(for proc: IOProc) throws -> AudioDeviceIOProcID {
        var procID: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcID(
            id,
            {
                guard let proc = $6 else {
                    assertionFailure()
                    return noErr
                }
                Unmanaged<IOProc>.fromOpaque(proc).takeUnretainedValue()._proc(
                    $0,
                    $1,
                    $2,
                    $3,
                    $4,
                    $5
                )
                return noErr
            },
            UnsafeMutableRawPointer(Unmanaged.passUnretained(proc).toOpaque()),
            &procID
        )
        guard status == kAudioHardwareNoError else {
            throw AudioHardwareError(status)
        }
        guard let procID else {
            throw AudioHardwareError(kAudioHardwareUnspecifiedError)
        }
        return procID
    }

    fileprivate func destroyIOProcID(_ procID: AudioDeviceIOProcID) {
        _ = AudioDeviceDestroyIOProcID(id, procID)
    }

    fileprivate func startStreaming(_ procID: AudioDeviceIOProcID) throws {
        let status = AudioDeviceStart(id, procID)
        guard status == kAudioHardwareNoError else {
            throw AudioHardwareError(status)
        }
    }

    fileprivate func stopStreaming(_ procID: AudioDeviceIOProcID) {
        AudioDeviceStop(id, procID)
    }
}
