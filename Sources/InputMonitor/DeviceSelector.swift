// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio

func selectDevices() throws -> (input: AudioDevice, output: AudioDevice)? {
    let devices = try AudioSystem.devices

    for (i, device) in devices.enumerated() {
        do {
            let name = try device.name
            let inputCount = try device.channelCount(of: .input)
            let outputCount = try device.channelCount(of: .output)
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
