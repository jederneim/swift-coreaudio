// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio
import Foundation
import Testing

@testable import SwiftCoreAudio

@Suite struct AudioAggregateDeviceDescriptionTests {
    typealias Description = AudioAggregateDevice.Description
    typealias SubDevice = AudioAggregateDevice.SubDevice
    typealias SubTap = AudioAggregateDevice.SubTap

    @Test func emptyDescriptionHasNoKeys() {
        #expect(Description().audioDictionary.isEmpty)
        #expect(SubDevice.Description().audioDictionary.isEmpty)
        #expect(SubTap.Description().audioDictionary.isEmpty)
    }

    @Test func propertiesUseCoreAudioKeys() {
        var description = Description()
        description.uid = "uid"
        description.name = "name"
        description.mainSubDevice = "main"
        description.clockDevice = "clock"
        description.isPrivate = true
        description.isStacked = false
        description.tapAutoStart = true

        let dictionary = description.audioDictionary
        #expect(dictionary.count == 7)
        #expect(dictionary[kAudioAggregateDeviceUIDKey] as? String == "uid")
        #expect(dictionary[kAudioAggregateDeviceNameKey] as? String == "name")
        #expect(dictionary[kAudioAggregateDeviceMainSubDeviceKey] as? String == "main")
        #expect(dictionary[kAudioAggregateDeviceClockDeviceKey] as? String == "clock")
        // Core Audio expects Boolean values to be stored as integers.
        #expect(dictionary[kAudioAggregateDeviceIsPrivateKey] as? Int == 1)
        #expect(dictionary[kAudioAggregateDeviceIsStackedKey] as? Int == 0)
        #expect(dictionary[kAudioAggregateDeviceTapAutoStartKey] as? Int == 1)
    }

    @Test func assigningNilRemovesKey() {
        var description = Description()
        description.uid = "uid"
        description.isPrivate = true
        description.subDevices = [.init()]

        description.uid = nil
        description.isPrivate = nil
        description.subDevices = nil
        #expect(description.audioDictionary.isEmpty)
    }

    // Core Audio returns descriptions as Core Foundation objects.
    @Test func nestedDescriptionsSurviveCoreFoundationRoundTrip() throws {
        var subDevice = SubDevice.Description()
        subDevice.uid = "device"
        subDevice.name = "device name"
        subDevice.inputChannels = 2
        subDevice.outputChannels = 0
        subDevice.extraInputLatency = 16
        subDevice.extraOutputLatency = 32
        subDevice.driftCompensation = true
        subDevice.driftCompensationQuality = .high

        var subTap = SubTap.Description()
        subTap.uid = "tap"
        subTap.extraInputLatency = 64
        subTap.extraOutputLatency = 128
        subTap.driftCompensation = false
        subTap.driftCompensationQuality = .max

        var description = Description()
        description.subDevices = [subDevice, .init()]
        description.tapList = [subTap]

        let cfDictionary = description.audioDictionary as CFDictionary
        let restored = Description(
            audioDictionary: try #require(cfDictionary as? [String: Any])
        )

        let subDevices = try #require(restored.subDevices)
        #expect(subDevices.count == 2)
        #expect(subDevices[0].uid == "device")
        #expect(subDevices[0].name == "device name")
        #expect(subDevices[0].inputChannels == 2)
        #expect(subDevices[0].outputChannels == 0)
        #expect(subDevices[0].extraInputLatency == 16)
        #expect(subDevices[0].extraOutputLatency == 32)
        #expect(subDevices[0].driftCompensation == true)
        #expect(subDevices[0].driftCompensationQuality == .high)
        #expect(subDevices[1].audioDictionary.isEmpty)

        let taps = try #require(restored.tapList)
        #expect(taps.count == 1)
        #expect(taps[0].uid == "tap")
        #expect(taps[0].extraInputLatency == 64)
        #expect(taps[0].extraOutputLatency == 128)
        #expect(taps[0].driftCompensation == false)
        #expect(taps[0].driftCompensationQuality == .max)
    }

    @Test func mismatchedValueTypeReadsAsNil() {
        let description = Description(audioDictionary: [kAudioAggregateDeviceUIDKey: 1])
        #expect(description.uid == nil)
    }
}
