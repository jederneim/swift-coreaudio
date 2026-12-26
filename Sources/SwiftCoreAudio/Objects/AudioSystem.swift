// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

public enum AudioSystem {
    private static let impl = CoreAudio.AudioHardwareSystem.shared
}

// Property accessors (getters)
extension AudioSystem {
    public static var devices: [AudioDevice] { get throws {
        return try impl.devices.map { .init(id: $0.id) }
    }}

    public static func translate(uid: String) throws -> AudioDevice? {
        return try impl.device(forUID: uid).map { .init(id: $0.id) }
    }

    public static var defaultInputDevice: AudioDevice? { get throws {
        return try impl.defaultInputDevice.map { .init(id: $0.id) }
    }}

    public static var defaultOutputDevice: AudioDevice? { get throws {
        return try impl.defaultOutputDevice.map { .init(id: $0.id) }
    }}

    public static var defaultSystemOutputDevice: AudioDevice? { get throws {
        return try impl.defaultSoundEffectsDevice.map { .init(id: $0.id) }
    }}

    // kAudioHardwarePropertyMixStereoToMono

    // kAudioHardwarePropertyPlugInList

    // kAudioHardwarePropertyTranslateBundleIDToPlugIn

    // kAudioHardwarePropertyTransportManagerList

    // kAudioHardwarePropertyTranslateBundleIDToTransportManager

    // kAudioHardwarePropertyBoxList

    // kAudioHardwarePropertyTranslateUIDToBox

    // kAudioHardwarePropertyClockDeviceList

    // kAudioHardwarePropertyTranslateUIDToClockDevice

    // kAudioHardwarePropertyProcessIsMain

    // kAudioHardwarePropertyIsInitingOrExiting

    // kAudioHardwarePropertyUserIDChanged

    public static var isInputMuted: Bool { get throws {
        return try impl.isProcessInputMuted
    }}

    // kAudioHardwarePropertyProcessIsAudible

    // kAudioHardwarePropertySleepingIsAllowed

    // kAudioHardwarePropertyUnloadingIsAllowed

    // kAudioHardwarePropertyHogModeIsAllowed

    // kAudioHardwarePropertyUserSessionIsActiveOrHeadless

    public static var powerHint: AudioHardwarePowerHint { get throws {
        return try impl.powerHint
    }}

    // kAudioHardwarePropertyProcessObjectList

    // kAudioHardwarePropertyTranslatePIDToProcessObject

    // kAudioHardwarePropertyTapList

    // kAudioHardwarePropertyTranslateUIDToTap
}

// Property accessors (setters)
extension AudioSystem {
    public static func setPowerHint(to hint: AudioHardwarePowerHint) throws {
        try impl.setPowerHint(hint)
    }
}
