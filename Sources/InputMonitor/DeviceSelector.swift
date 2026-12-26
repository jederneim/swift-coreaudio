// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio
import CoreAudio

func selectDevices() throws -> (input: AudioHardwareDevice, output: AudioHardwareDevice)? {
    let devices = try AudioHardwareSystem.shared.devices

    for (i, device) in devices.enumerated() {
        do {
            let name = try device.name
            let inputCount = try device.inputStreamConfiguration.channelCount
            let outputCount = try device.outputStreamConfiguration.channelCount
            print("\(i): \(name) (in: \(inputCount), out: \(outputCount))")
        } catch {
            continue
        }
    }

    print("")

    print("choose an input device: ", terminator: "")
    guard let strInputDeviceIndex = readLine(strippingNewline: true) else {
        print("error: failed to read input")
        return nil
    }
    guard let inputDeviceIndex = Int(strInputDeviceIndex) else {
        print("error: invalid string")
        return nil
    }
    guard 0 <= inputDeviceIndex && inputDeviceIndex < devices.count else {
        print("error: invalid index")
        return nil
    }

    print("choose an output device: ", terminator: "")
    guard let strOutputDeviceIndex = readLine(strippingNewline: true) else {
        print("error: failed to read input")
        return nil
    }
    guard let outputDeviceIndex = Int(strOutputDeviceIndex) else {
        print("error: invalid string")
        return nil
    }
    guard 0 <= outputDeviceIndex && outputDeviceIndex < devices.count else {
        print("error: invalid index")
        return nil
    }

    return (input: devices[inputDeviceIndex], output: devices[outputDeviceIndex])
}

extension [AudioBuffer] {
    fileprivate var channelCount: Int {
        return reduce(0) { $0 + Int($1.mNumberChannels) }
    }
}
