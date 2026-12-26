// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio
import Dispatch

extension AudioHardwareDevice {
    /// Registers a callback that performs I/O on this device.
    ///
    /// The callback is not called until `AudioIOProc.start()` is called.
    public func makeIOProc(_ callback: @escaping AudioIOProc.Callback) throws -> AudioIOProc {
        return try AudioIOProc(self, callback)
    }
}

/// A callback registered with an audio device.
///
/// This class is not thread-safe. Call `stop()` before releasing an instance.
public final class AudioIOProc {
    /// The type of function called on every I/O cycle.
    ///
    /// It is called on a real-time thread. It must not block, allocate memory, or take locks.
    /// The pointers are valid only during the call.
    public typealias Callback =
        @Sendable (
            _ now: UnsafePointer<AudioTimeStamp>,
            _ inputBuffers: UnsafeBufferPointer<AudioBuffer>,
            _ inputTime: UnsafePointer<AudioTimeStamp>,
            _ outputBuffers: UnsafeMutableBufferPointer<AudioBuffer>,
            _ outputTime: UnsafePointer<AudioTimeStamp>
        ) -> Void

    // Everything the I/O thread needs. The I/O thread never touches `AudioIOProc` itself.
    private final class Context: @unchecked Sendable {
        let device: AudioHardwareDevice
        let callback: Callback
        let state: StreamingState = .init()

        // This is written only once, before streaming starts.
        // Implicitly unwrapped because creating the ID requires the context.
        var procID: AudioDeviceIOProcID!

        init(_ device: AudioHardwareDevice, _ callback: @escaping Callback) {
            self.device = device
            self.callback = callback
        }

        func stopDevice() {
            AudioDeviceStop(device.id, procID)
        }
    }
    private let context: Context

    // `false` if Core Audio might still be using `context`.
    private var isStopConfirmed = true

    // Core Audio does not document when the last call to an IOProc returns relative to
    // `AudioDeviceStop()` and `AudioDeviceDestroyIOProcID()`. In particular, the I/O thread is
    // still inside the IOProc when it reports that streaming has stopped.
    // This is a heuristic: it is far longer than an I/O cycle, but is not a guarantee.
    private static let contextGracePeriod: DispatchTimeInterval = .seconds(1)

    fileprivate init(_ device: AudioHardwareDevice, _ callback: @escaping Callback) throws {
        self.context = .init(device, callback)

        var procID: AudioDeviceIOProcID?
        let status = AudioDeviceCreateIOProcID(
            device.id,
            Self.ioProc,
            Unmanaged.passUnretained(context).toOpaque(),
            &procID
        )
        guard status == kAudioHardwareNoError else {
            throw AudioHardwareError(status)
        }
        guard let procID else {
            throw AudioHardwareError(kAudioHardwareUnspecifiedError)
        }
        context.procID = procID
    }

    deinit {
        if isRunning {
            assertionFailure("AudioIOProc must be stopped before it is released")
            stop()
        }

        AudioDeviceDestroyIOProcID(context.device.id, context.procID)

        if isStopConfirmed {
            DispatchQueue.global().asyncAfter(deadline: .now() + Self.contextGracePeriod) {
                [context] in
                withExtendedLifetime(context) {}
            }
        } else {
            // The I/O thread may be stuck and resume at any time.
            // Leaking the context is better than a use-after-free.
            _ = Unmanaged.passRetained(context)
        }
    }

    /// Whether streaming has been started and has not been requested to stop.
    ///
    /// This remains `true` if the device stops by itself, for example, because it was removed.
    public var isRunning: Bool {
        return context.state.isRunning
    }

    /// Starts streaming.
    ///
    /// This throws `kAudioHardwareIllegalOperationError` if streaming has not been stopped.
    public func start() throws {
        let isStarted = try context.state.start {
            let status = AudioDeviceStart(context.device.id, context.procID)
            guard status == kAudioHardwareNoError else {
                throw AudioHardwareError(status)
            }
        }
        guard isStarted else {
            throw AudioHardwareError(kAudioHardwareIllegalOperationError)
        }
    }

    /// Stops streaming and waits until it has actually stopped.
    ///
    /// This normally takes a few I/O cycles, but it may block for 10 seconds or longer if the
    /// device does not respond. Do not call this from the callback.
    ///
    /// The callback, along with everything it captures, may be kept alive for a short time after
    /// the `AudioIOProc` is released.
    public func stop() {
        let isConfirmed = context.state.stop(
            timeout: stopTimeout,
            isDeviceRunning: {
                // Assume that the device is running if its state is unknown.
                (try? context.device.isRunning) ?? true
            },
            stopDevice: context.stopDevice
        )
        if !isConfirmed {
            isStopConfirmed = false
        }
    }

    private var stopTimeout: Duration {
        let device = context.device
        let sampleRates = [try? device.actualSampleRate, try? device.nominalSampleRate]
        let sampleRate = sampleRates.compactMap { $0 }.first { $0 > 0 } ?? 44100
        let bufferSize = (try? device.bufferFrameSize).flatMap { $0 > 0 ? $0 : nil } ?? 4096
        let cycle = Double(bufferSize) / sampleRate
        return .seconds(max(10, cycle * 100))
    }

    private static let ioProc: AudioDeviceIOProc = {
        (device, now, inputData, inputTime, outputData, outputTime, clientData) in
        guard let clientData else {
            assertionFailure()
            return noErr
        }
        let context = Unmanaged<Context>.fromOpaque(clientData).takeUnretainedValue()

        guard context.state.shouldProcess(stopDevice: context.stopDevice) else {
            return noErr
        }

        // For some reason, there is no immutable version of
        // `UnsafeMutableAudioBufferListPointer`.
        let inputBuffers = UnsafeBufferPointer<AudioBuffer>(
            start: inputData.pointer(to: \.mBuffers),
            count: Int(inputData.pointee.mNumberBuffers)
        )
        let outputBuffers = UnsafeMutableBufferPointer<AudioBuffer>(
            start: outputData.pointer(to: \.mBuffers),
            count: Int(outputData.pointee.mNumberBuffers)
        )

        context.callback(now, inputBuffers, inputTime, outputBuffers, outputTime)
        return noErr
    }
}
