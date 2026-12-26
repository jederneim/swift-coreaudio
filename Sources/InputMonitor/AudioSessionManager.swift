// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio
import CoreAudio

final class AudioSessionManager {
    private var task: Task<Void, Never>?
    private let processor: AudioSession.Processor
    private let inputDevice: AudioHardwareDevice
    private let outputDevice: AudioHardwareDevice

    init(processor: AudioSession.Processor, input: AudioHardwareDevice, output: AudioHardwareDevice) {
        self.task = nil
        self.processor = processor
        self.inputDevice = input
        self.outputDevice = output
    }

    deinit {
        stop()
    }

    var isRunning: Bool {
        task != nil
    }

    func start() throws {
        guard !isRunning else {
            throw AudioSession.Error.alreadyRunning
        }

        let processor = self.processor
        let inputDevice = self.inputDevice
        let outputDevice = self.outputDevice

        task = Task {
            while !Task.isCancelled {
                do {
                    print("=== start a new session ===")

                    let devicePair = try AudioDevicePair(
                        input: inputDevice,
                        output: outputDevice,
                        timingSource: .input
                    )

                    let changes = try await devicePair.device.propertyChanges()

                    let session = AudioSession(processor: processor)
                    try session.connect(to: devicePair.device)
                    try session.start()

                    changeLoop: for await address in changes {
                        switch address.mSelector {
                        case kAudioDevicePropertyDeviceHasChanged,
                            kAudioDevicePropertyStreams,
                            kAudioDevicePropertyNominalSampleRate:
                            print("# need to restart")
                            break changeLoop
                        default:
                            break
                        }
                    }

                    // Stop using the device pair before it is destroyed. This also keeps the
                    // session alive during the loop.
                    session.disconnect()
                } catch {
                    print("error: failed to start a new session \(error)")
                    break
                }
            }
        }
    }

    func stop() {
        guard isRunning else {
            return
        }

        task?.cancel()
        task = nil
    }
}
