// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio
import CoreAudio

final class AudioSession {
    protocol Processor: Sendable {
        func setup(_ device: AudioHardwareDevice) throws
        func cleanup()
        var callback: AudioIOProc.Callback { get }
    }

    enum Error: Swift.Error {
        case notConnected
        case alreadyRunning
    }

    private struct Session: ~Copyable {
        var ioProc: AudioIOProc
        var device: AudioHardwareDevice
    }
    private var session: Session?

    private let processor: Processor

    var device: AudioHardwareDevice? {
        return session?.device
    }

    var isConnected: Bool {
        return session != nil
    }

    var isRunning: Bool {
        return session?.ioProc.isRunning ?? false
    }

    init(processor: Processor) {
        self.session = nil
        self.processor = processor
    }

    deinit {
        disconnect()
    }

    func connect(to device: AudioHardwareDevice) throws {
        disconnect()

        try processor.setup(device)

        do {
            let ioProc = try device.makeIOProc(processor.callback)
            session = .init(ioProc: ioProc, device: device)
        } catch {
            processor.cleanup()
            throw error
        }
    }

    func disconnect() {
        guard isConnected else {
            return
        }

        stop()
        processor.cleanup()
        session = nil
    }

    func start() throws {
        if !isConnected {
            throw Error.notConnected
        }

        if isRunning {
            throw Error.alreadyRunning
        }

        try session?.ioProc.start()
    }

    func stop() {
        guard isRunning else {
            return
        }

        session?.ioProc.stop()
    }
}
