// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio

final class AudioSessionManager {
    private var task: Task<Void, Never>?
    private let processor: AudioSession.Processor
    private let inputDevice: AudioDevice
    private let outputDevice: AudioDevice

    init(processor: AudioSession.Processor, input: AudioDevice, output: AudioDevice) {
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

                    let notifications = try await devicePair.device.notifications

                    let session = AudioSession(processor: processor)
                    try session.connect(to: devicePair.device)
                    try session.start()

                    notificationLoop: for await notification in notifications {
                        print(notification)
                        switch notification {
                        case .deviceHasChanged, .streamsChanged, .nominalSampleRateChanged:
                            print("# need to restart")
                            break notificationLoop
                        default:
                            break
                        }
                    }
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
