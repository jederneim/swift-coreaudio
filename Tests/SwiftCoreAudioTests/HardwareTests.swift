// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio
import Foundation
import Synchronization
import Testing

@testable import SwiftCoreAudio

// These tests need an output device, and may need permission to use the microphone if the device
// also has inputs. They play only silence.
@Suite(
    .serialized,
    .timeLimit(.minutes(1)),
    .enabled(
        if: ProcessInfo.processInfo.environment["SWIFT_COREAUDIO_HARDWARE_TESTS"] == "1",
        "Set SWIFT_COREAUDIO_HARDWARE_TESTS=1 to run hardware tests"
    )
)
struct HardwareTests {
    private final class Counter: Sendable {
        private let _value: Atomic<Int> = .init(0)
        var value: Int { _value.load(ordering: .relaxed) }

        func increment() {
            _value.add(1, ordering: .relaxed)
        }

        func waitUntilExceeds(_ threshold: Int) async throws {
            while value <= threshold {
                try await Task.sleep(for: .milliseconds(1))
            }
        }
    }

    private let device: AudioHardwareDevice

    init() throws {
        device = try #require(try AudioHardwareSystem.shared.defaultOutputDevice)
    }

    private func makeSilentIOProc(counter: Counter) throws -> AudioIOProc {
        return try device.makeIOProc { _, _, _, outputBuffers, _ in
            for buffer in outputBuffers {
                if let data = buffer.mData {
                    memset(data, 0, Int(buffer.mDataByteSize))
                }
            }
            counter.increment()
        }
    }

    @Test func ioProcCanBeRestarted() async throws {
        let counter = Counter()
        let ioProc = try makeSilentIOProc(counter: counter)

        for _ in 0..<5 {
            let count = counter.value
            try ioProc.start()
            #expect(ioProc.isRunning)
            #expect(throws: AudioHardwareError.self) { try ioProc.start() }
            try await counter.waitUntilExceeds(count)

            ioProc.stop()
            #expect(!ioProc.isRunning)
            let stoppedCount = counter.value
            try await Task.sleep(for: .milliseconds(50))
            #expect(counter.value == stoppedCount)
        }
    }

    @Test func ioProcCanBeReleasedImmediatelyAfterStopping() async throws {
        for _ in 0..<20 {
            let counter = Counter()
            let ioProc = try makeSilentIOProc(counter: counter)
            try ioProc.start()
            try await counter.waitUntilExceeds(0)
            ioProc.stop()
        }
    }

    @Test func callbackIsReleasedAfterIOProc() async throws {
        weak var weakCounter: Counter?
        do {
            let counter = Counter()
            weakCounter = counter
            let ioProc = try makeSilentIOProc(counter: counter)
            try ioProc.start()
            try await counter.waitUntilExceeds(0)
            ioProc.stop()
        }
        while weakCounter != nil {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func aggregateDeviceIsDestroyedWithItsOwner() async throws {
        var subDevice = AudioAggregateDevice.SubDevice.Description()
        subDevice.uid = try device.uid

        let uid = UUID().uuidString
        var description = AudioAggregateDevice.Description()
        description.uid = uid
        description.name = "SwiftCoreAudio Test"
        description.isPrivate = true
        description.subDevices = [subDevice]
        description.mainSubDevice = subDevice.uid

        do {
            let aggregateDevice = try AudioAggregateDevice(description: description)
            #expect(try aggregateDevice.device.uid == uid)
            let composition = try #require(try aggregateDevice.device.compositionDescription)
            #expect(composition.uid == uid)
            #expect(composition.isPrivate == true)
            #expect(composition.subDevices?.map(\.uid) == [subDevice.uid])
        }

        // Core Audio destroys the device asynchronously.
        while try AudioHardwareSystem.shared.device(forUID: uid) != nil {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @Test func propertyChangesAreReported() async throws {
        let changes = try await device.propertyChanges()
        var iterator = changes.makeAsyncIterator()
        #expect(await iterator.next() == .wildcard)

        let counter = Counter()
        let ioProc = try makeSilentIOProc(counter: counter)
        try ioProc.start()
        while let address = await iterator.next() {
            if address.mSelector == kAudioDevicePropertyDeviceIsRunning {
                break
            }
        }
        ioProc.stop()
    }
}
