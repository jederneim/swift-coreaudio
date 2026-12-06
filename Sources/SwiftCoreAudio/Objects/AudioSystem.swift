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

// Property change notifications
extension AudioSystem {
    public enum Notification: Sendable, Equatable, Hashable {
        case notificationStarted
        case deviceListChanged
        case defaultInputDeviceChanged
        case defaultOutputDeviceChanged
        case defaultSystemOutputDeviceChanged
        case inputMuteStateChanged
        case outputMuteStateChanged
        case serviceRestarted
        case powerHintChanged

        init?(rawValue: AudioObject.Notification) {
            switch rawValue.address.mSelector {
            case kAudioObjectPropertySelectorWildcard:
                self = .notificationStarted
            case kAudioHardwarePropertyDevices:
                self = .deviceListChanged
            case kAudioHardwarePropertyDefaultInputDevice:
                self = .defaultInputDeviceChanged
            case kAudioHardwarePropertyDefaultOutputDevice:
                self = .defaultOutputDeviceChanged
            case kAudioHardwarePropertyDefaultSystemOutputDevice:
                self = .defaultSystemOutputDeviceChanged
            case kAudioHardwarePropertyProcessInputMute:
                self = .inputMuteStateChanged
            case kAudioHardwarePropertyProcessIsAudible:
                self = .outputMuteStateChanged
            case kAudioHardwarePropertyServiceRestarted:
                self = .serviceRestarted
            case kAudioHardwarePropertyPowerHint:
                self = .powerHintChanged
            default:
                return nil
            }
        }
    }

    public typealias Notifications = AsyncCompactMapSequence<
        AsyncStream<AudioObject.Notification>,
        Notification
    >
    public static var notifications: Notifications {
        get async throws {
            return try await AudioObject
                .notifications(for: impl.id)
                .compactMap { .init(rawValue: $0) }
        }
    }
}
