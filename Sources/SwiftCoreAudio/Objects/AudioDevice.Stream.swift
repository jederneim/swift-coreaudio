// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

extension AudioDevice {
    public nonisolated struct Stream: Sendable, Identifiable {
        private let impl: CoreAudio.AudioHardwareStream

        public typealias ID = AudioStreamID
        public var id: ID { impl.id }
        public init(id: ID) {
            self.impl = .init(id: id)
        }
    }
}

extension AudioDevice.Stream: Equatable {
    public static func == (_ lhs: Self, _ rhs: Self) -> Bool {
        return lhs.id == rhs.id
    }
}

extension AudioDevice.Stream: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension AudioDevice.Stream {
    // NOTE: Built-in devices may report the following terminal types:
    //   - Built-in microphone: usb.microphone
    //   - External microphone: usb.desktopMicrophone
    //   - Built-in speaker: usb.speaker
    //   - External headphone: usb.headphone
    public nonisolated enum TerminalType: Sendable, Equatable, Hashable {
        case unknown
        case line
        case digitalAudioInterface
        case speaker
        case headphones
        case lfeSpeaker
        case receiverSpeaker
        case microphone
        case headsetMicrophone
        case receiverMicrophone
        case tty
        case hdmi
        case displayPort

        // The terminal type is defined by the USB-IF.
        // Some non-USB devices also use it.
        case usb(USBTerminalType)

        case undefined(UInt32)
    }

    // Universal Serial Bus Device Class Definition for Terminal Types 1.0
    public nonisolated enum USBTerminalType: UInt16, Sendable, Equatable, Hashable {
        // 2.1 USB Terminal Types
        case usbUndefined = 0x0100
        case usbStreaming = 0x0101
        case usbVendorSpecific = 0x01FF

        // 2.2 Input Terminal Types
        case inputUndefined = 0x0200
        case microphone = 0x0201
        case desktopMicrophone = 0x0202
        case personalMicrophone = 0x0203
        case omniDirectionalMicrophone = 0x0204
        case microphoneArray = 0x0205
        case processingMicrophoneArray = 0x0206

        // 2.3 Output Terminal Types
        case outputUndefined = 0x0300
        case speaker = 0x0301
        case headphone = 0x0302
        case headMountedDisplayAudio = 0x0303
        case desktopSpeaker = 0x0304
        case roomSpeaker = 0x0305
        case communicationSpeaker = 0x0306
        case lowFrequencyEffectsSpeaker = 0x0307

        // 2.4 Bi-directional Terminal Types
        case biDirectionalUndefined = 0x0400
        case handset = 0x0401
        case headset = 0x0402
        case speakerphoneNoEchoReduction = 0x0403
        case echoSuppressingSpeakerphone = 0x0404
        case echoCancelingSpeakerphone = 0x0405

        // 2.5 Telephony Terminal Types
        case telephonyUndefined = 0x0500
        case phoneLine = 0x0501
        case telephone = 0x0502
        case downLinePhone = 0x0503

        // 2.6 External Terminal Types
        case externalUndefined = 0x0600
        case analogConnector = 0x0601
        case digitalAudioInterface = 0x0602
        case lineConnector = 0x0603
        case legacyAudioConnector = 0x0604
        case spdifInterface = 0x0605
        case ieee1394DAStream = 0x0606
        case ieee1394DVStreamSoundtrack = 0x0607

        // 2.7 Embedded Function Terminal Types
        case embeddedUndefined = 0x0700
        case levelCalibrationNoiseSource = 0x0701
        case equalizationNoise = 0x0702
        case cdPlayer = 0x0703
        case dat = 0x0704
        case dcc = 0x0705
        case miniDisk = 0x0706
        case analogTape = 0x0707
        case phonograph = 0x0708
        case vcrAudio = 0x0709
        case videoDiscAudio = 0x070A
        case dvdAudio = 0x070B
        case tvTunerAudio = 0x070C
        case satelliteReceiverAudio = 0x070D
        case cableTunerAudio = 0x070E
        case dssAudio = 0x070F
        case radioReceiver = 0x0710
        case radioTransmitter = 0x0711
        case multiTrackRecorder = 0x0712
        case synthesizer = 0x0713
    }
}

extension AudioDevice.Stream.TerminalType: RawRepresentable {
    public init(rawValue: UInt32) {
        switch rawValue {
        case kAudioStreamTerminalTypeUnknown: self = .unknown
        case kAudioStreamTerminalTypeLine: self = .line
        case kAudioStreamTerminalTypeDigitalAudioInterface: self = .digitalAudioInterface
        case kAudioStreamTerminalTypeSpeaker: self = .speaker
        case kAudioStreamTerminalTypeHeadphones: self = .headphones
        case kAudioStreamTerminalTypeLFESpeaker: self = .lfeSpeaker
        case kAudioStreamTerminalTypeReceiverSpeaker: self = .receiverSpeaker
        case kAudioStreamTerminalTypeMicrophone: self = .microphone
        case kAudioStreamTerminalTypeHeadsetMicrophone: self = .headsetMicrophone
        case kAudioStreamTerminalTypeReceiverMicrophone: self = .receiverMicrophone
        case kAudioStreamTerminalTypeTTY: self = .tty
        case kAudioStreamTerminalTypeHDMI: self = .hdmi
        case kAudioStreamTerminalTypeDisplayPort: self = .displayPort

        default:
            if let usbRawValue = UInt16(exactly: rawValue),
               let usbTerminalType = AudioDevice.Stream.USBTerminalType(rawValue: usbRawValue)
            {
                self = .usb(usbTerminalType)
            } else {
                self = .undefined(rawValue)
            }
        }
    }

    public var rawValue: UInt32 {
        switch self {
        case .unknown: return kAudioStreamTerminalTypeUnknown
        case .line: return kAudioStreamTerminalTypeLine
        case .digitalAudioInterface: return kAudioStreamTerminalTypeDigitalAudioInterface
        case .speaker: return kAudioStreamTerminalTypeSpeaker
        case .headphones: return kAudioStreamTerminalTypeHeadphones
        case .lfeSpeaker: return kAudioStreamTerminalTypeLFESpeaker
        case .receiverSpeaker: return kAudioStreamTerminalTypeReceiverSpeaker
        case .microphone: return kAudioStreamTerminalTypeMicrophone
        case .headsetMicrophone: return kAudioStreamTerminalTypeHeadsetMicrophone
        case .receiverMicrophone: return kAudioStreamTerminalTypeReceiverMicrophone
        case .tty: return kAudioStreamTerminalTypeTTY
        case .hdmi: return kAudioStreamTerminalTypeHDMI
        case .displayPort: return kAudioStreamTerminalTypeDisplayPort

        case .usb(let usbTerminalType): return UInt32(usbTerminalType.rawValue)

        case .undefined(let rawValue): return rawValue
        }
    }
}

// Property accessors (getters)
extension AudioDevice.Stream {
    public var isActive: Bool { get throws {
        return try impl.isActive
    }}

    public var direction: AudioStreamDirection { get throws {
        guard let direction = AudioStreamDirection(rawValue:  try impl.direction) else {
            throw AudioHardwareError(kAudioHardwareUnspecifiedError)
        }
        return direction
    }}

    public var terminalType: TerminalType { get throws {
        return .init(rawValue: try impl.terminalType)
    }}

    // The channel number is 0-based.
    public var startingChannel: Int { get throws {
        let rawValue = try impl.startingChannel
        guard rawValue > 0 else {
            throw AudioHardwareError(kAudioHardwareUnspecifiedError)
        }
        return rawValue - 1
    }}

    public var latency: Int { get throws {
        return try impl.latency
    }}

    public var virtualFormat: AudioStreamFormat? { get throws {
        return .init(rawValue: try impl.virtualFormat)
    }}

    public var availableVirtualFormats: [AudioSampleRate: [AudioFrameFormat]] { get throws {
        return AudioStreamFormat.convert(try impl.availableVirtualFormats)
    }}

    // This device can be used even if its physical format is not supported, as long as its
    // virtual format is supported.
    public var physicalFormat: AudioStreamFormat? { get throws {
        return .init(rawValue: try impl.physicalFormat)
    }}

    public var availablePhysicalFormats: [AudioSampleRate: [AudioFrameFormat]] { get throws {
        return AudioStreamFormat.convert(try impl.availablePhysicalFormats)
    }}
}

// Property accessors (setters)
extension AudioDevice.Stream {
    func setVirtualFormat(to format: AudioStreamFormat) throws {
        try impl.setVirtualFormat(format.rawValue)
    }

    func setPhysicalFormat(to format: AudioStreamFormat) throws {
        try impl.setPhysicalFormat(format.rawValue)
    }
}
