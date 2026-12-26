// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio
import CoreAudio
import Foundation

struct AudioDevicePair: ~Copyable {
    private let aggregateDevice: AudioAggregateDevice
    var device: AudioHardwareAggregateDevice { aggregateDevice.device }

    init(
        input inputObject: AudioHardwareDevice,
        output outputObject: AudioHardwareDevice,
        timingSource: AudioHardwareDirection
    ) throws {
        let inputSubDeviceDescriptions = try Self.makeSubDeviceDescriptions(
            for: inputObject,
            as: .input,
            isTimingSource: timingSource == .input
        )

        let outputSubDeviceDescriptions = try Self.makeSubDeviceDescriptions(
            for: outputObject,
            as: .output,
            isTimingSource: timingSource == .output
        )

        let aggregateDeviceDescription = try Self.makeAggregateDeviceDescription(
            name: "Device Pair",
            subDeviceDescriptions: inputSubDeviceDescriptions + outputSubDeviceDescriptions
        )

        let aggregateDevice = try AudioAggregateDevice(description: aggregateDeviceDescription)
        self.aggregateDevice = aggregateDevice
    }
}

extension AudioDevicePair {
    private static func makeSubDeviceDescription(
        basedOn description: AudioAggregateDevice.SubDevice.Description,
        as direction: AudioHardwareDirection,
        isTimingSource: Bool = false
    ) -> AudioAggregateDevice.SubDevice.Description? {
        var inputChannels = description.inputChannels
        var outputChannels = description.outputChannels
        var driftCompensation = description.driftCompensation

        switch direction {
        case .input:
            if let inputChannelCount = description.inputChannels,
                inputChannelCount == 0
            {
                return nil
            }
            outputChannels = 0
        case .output:
            if let outputChannelCount = description.outputChannels,
                outputChannelCount == 0
            {
                return nil
            }
            inputChannels = 0
        @unknown default:
            return nil
        }

        if !isTimingSource {
            driftCompensation = true
        }

        var newDescription = description
        newDescription.inputChannels = inputChannels
        newDescription.outputChannels = outputChannels
        newDescription.driftCompensation = driftCompensation
        return newDescription
    }

    private static func makeSubDeviceDescriptions(
        for object: AudioHardwareDevice,
        as direction: AudioHardwareDirection,
        isTimingSource: Bool = false
    ) throws -> [AudioAggregateDevice.SubDevice.Description] {
        return try Self.descriptions(of: object).compactMap {
            makeSubDeviceDescription(
                basedOn: $0,
                as: direction,
                isTimingSource: isTimingSource
            )
        }
    }

    // The returned array can have multiple descriptions if the device is an aggregate device.
    // Only the UIDs are guaranteed to be populated.
    private static func descriptions(
        of object: AudioHardwareDevice
    ) throws -> [AudioAggregateDevice.SubDevice.Description] {
        if try object.transportType == kAudioDeviceTransportTypeAggregate {
            let aggregateDevice = AudioHardwareAggregateDevice(id: object.id)
            guard let composition = try aggregateDevice.compositionDescription else {
                // The aggregate device is probably empty.
                return []
            }

            guard let descriptions = composition.subDevices else {
                // The aggregate device is probably empty.
                return []
            }

            return descriptions.filter { $0.uid != nil }
        } else {
            var description = AudioAggregateDevice.SubDevice.Description()
            description.uid = try object.uid
            return [description]
        }
    }
}

extension AudioDevicePair {
    private static func makeAggregateDeviceDescription(
        name: String,
        subDeviceDescriptions: [AudioAggregateDevice.SubDevice.Description],
        isPrivate: Bool = true
    ) throws -> AudioAggregateDevice.Description {
        // The first device is the tentative timing source, if any.
        var timingSourceUID: String? = nil
        if let subDeviceDescription = subDeviceDescriptions.first {
            timingSourceUID = subDeviceDescription.uid
            assert(timingSourceUID != nil)
        }

        // Look for a device whose "drift" is 0.
        for subDeviceDescription in subDeviceDescriptions {
            guard let deviceUID = subDeviceDescription.uid else {
                assertionFailure()
                continue
            }

            if let driftCompensation = subDeviceDescription.driftCompensation, driftCompensation
            {
                continue
            }

            timingSourceUID = deviceUID
            break
        }

        var description = AudioAggregateDevice.Description()
        description.uid = UUID().uuidString
        description.name = name
        description.subDevices = subDeviceDescriptions
        description.mainSubDevice = timingSourceUID
        description.isPrivate = isPrivate
        return description
    }
}
