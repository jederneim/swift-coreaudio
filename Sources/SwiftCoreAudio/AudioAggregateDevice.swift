// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

public struct AudioAggregateDevice: ~Copyable {
    public let device: AudioHardwareAggregateDevice

    public init(description: Description) throws {
        var id = AudioObjectID(kAudioObjectUnknown)
        let status = AudioHardwareCreateAggregateDevice(
            description.audioDictionary as CFDictionary,
            &id
        )
        guard status == kAudioHardwareNoError else {
            throw AudioHardwareError(status)
        }
        self.device = .init(id: id)
    }

    deinit {
        AudioHardwareDestroyAggregateDevice(device.id)
    }
}

extension AudioHardwareAggregateDevice {
    // `nil` means the device has no composition.
    public var compositionDescription: AudioAggregateDevice.Description? { get throws {
        do {
            return .init(audioDictionary: try composition)
        } catch let error as AudioHardwareError
            where error.error == kAudioHardwareUnknownPropertyError
        {
            return nil
        }
    }}
}

extension AudioAggregateDevice {
    public struct DriftCompensationQuality:
        Sendable, RawRepresentable, ExpressibleByIntegerLiteral, Equatable, Comparable
    {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        public init(integerLiteral value: IntegerLiteralType) {
            self.rawValue = value
        }

        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.rawValue < rhs.rawValue
        }
    }
}

extension AudioAggregateDevice {
    public struct Description {
        private var impl: AudioDictionary

        public init() {
            self.impl = .init()
        }
    }

    public enum SubDevice {
        public struct Description {
            private var impl: AudioDictionary

            public init() {
                self.impl = .init()
            }
        }
    }

    public enum SubTap {
        public struct Description {
            private var impl: AudioDictionary

            public init() {
                self.impl = .init()
            }
        }
    }
}

extension AudioAggregateDevice.DriftCompensationQuality: AudioDictionary.Compatible {
    var audioDictionaryValue: Int {
        return rawValue
    }

    init(audioDictionaryValue: Int) {
        self.rawValue = audioDictionaryValue
    }
}

extension AudioAggregateDevice.DriftCompensationQuality {
    private init(_ value: UInt32) {
        self.rawValue = Int(value)
    }

    public static let min: Self = .init(kAudioAggregateDriftCompensationMinQuality)
    public static let low: Self = .init(kAudioAggregateDriftCompensationLowQuality)
    public static let medium: Self = .init(kAudioAggregateDriftCompensationMediumQuality)
    public static let high: Self = .init(kAudioAggregateDriftCompensationHighQuality)
    public static let max: Self = .init(kAudioAggregateDriftCompensationMaxQuality)
}

extension AudioAggregateDevice.Description: AudioDictionary.Convertible {
    var audioDictionary: [String: Any] {
        impl.dictionary
    }

    init(audioDictionary: [String: Any]) {
        self.impl = .init(dictionary: audioDictionary)
    }
}

extension AudioAggregateDevice.SubDevice.Description: AudioDictionary.Convertible {
    var audioDictionary: [String: Any] {
        impl.dictionary
    }

    init(audioDictionary: [String: Any]) {
        self.impl = .init(dictionary: audioDictionary)
    }
}

extension AudioAggregateDevice.SubTap.Description: AudioDictionary.Convertible {
    var audioDictionary: [String: Any] {
        impl.dictionary
    }

    init(audioDictionary: [String: Any]) {
        self.impl = .init(dictionary: audioDictionary)
    }
}

extension AudioAggregateDevice.Description {
    public var uid: String? {
        get { impl[kAudioAggregateDeviceUIDKey] }
        set { impl[kAudioAggregateDeviceUIDKey] = newValue }
    }

    public var name: String? {
        get { impl[kAudioAggregateDeviceNameKey] }
        set { impl[kAudioAggregateDeviceNameKey] = newValue }
    }

    public var subDevices: [AudioAggregateDevice.SubDevice.Description]? {
        get { impl[kAudioAggregateDeviceSubDeviceListKey] }
        set { impl[kAudioAggregateDeviceSubDeviceListKey] = newValue }
    }

    public var mainSubDevice: String? {
        get { impl[kAudioAggregateDeviceMainSubDeviceKey] }
        set { impl[kAudioAggregateDeviceMainSubDeviceKey] = newValue }
    }

    public var clockDevice: String? {
        get { impl[kAudioAggregateDeviceClockDeviceKey] }
        set { impl[kAudioAggregateDeviceClockDeviceKey] = newValue }
    }

    public var isPrivate: Bool? {
        get { impl[kAudioAggregateDeviceIsPrivateKey] }
        set { impl[kAudioAggregateDeviceIsPrivateKey] = newValue }
    }

    public var isStacked: Bool? {
        get { impl[kAudioAggregateDeviceIsStackedKey] }
        set { impl[kAudioAggregateDeviceIsStackedKey] = newValue }
    }

    public var tapList: [AudioAggregateDevice.SubTap.Description]? {
        get { impl[kAudioAggregateDeviceTapListKey] }
        set { impl[kAudioAggregateDeviceTapListKey] = newValue }
    }

    public var tapAutoStart: Bool? {
        get { impl[kAudioAggregateDeviceTapAutoStartKey] }
        set { impl[kAudioAggregateDeviceTapAutoStartKey] = newValue }
    }
}

extension AudioAggregateDevice.SubDevice.Description {
    public var uid: String? {
        get { impl[kAudioSubDeviceUIDKey] }
        set { impl[kAudioSubDeviceUIDKey] = newValue }
    }

    public var name: String? {
        get { impl[kAudioSubDeviceNameKey] }
        set { impl[kAudioSubDeviceNameKey] = newValue }
    }

    public var inputChannels: Int? {
        get { impl[kAudioSubDeviceInputChannelsKey] }
        set { impl[kAudioSubDeviceInputChannelsKey] = newValue }
    }

    public var outputChannels: Int? {
        get { impl[kAudioSubDeviceOutputChannelsKey] }
        set { impl[kAudioSubDeviceOutputChannelsKey] = newValue }
    }

    public var extraInputLatency: Int? {
        get { impl[kAudioSubDeviceExtraInputLatencyKey] }
        set { impl[kAudioSubDeviceExtraInputLatencyKey] = newValue }
    }

    public var extraOutputLatency: Int? {
        get { impl[kAudioSubDeviceExtraOutputLatencyKey] }
        set { impl[kAudioSubDeviceExtraOutputLatencyKey] = newValue }
    }

    public var driftCompensation: Bool? {
        get { impl[kAudioSubDeviceDriftCompensationKey] }
        set { impl[kAudioSubDeviceDriftCompensationKey] = newValue }
    }

    public var driftCompensationQuality: AudioAggregateDevice.DriftCompensationQuality? {
        get { impl[kAudioSubDeviceDriftCompensationQualityKey] }
        set { impl[kAudioSubDeviceDriftCompensationQualityKey] = newValue }
    }
}

extension AudioAggregateDevice.SubTap.Description {
    public var uid: String? {
        get { impl[kAudioSubTapUIDKey] }
        set { impl[kAudioSubTapUIDKey] = newValue }
    }

    public var extraInputLatency: Int? {
        get { impl[kAudioSubTapExtraInputLatencyKey] }
        set { impl[kAudioSubTapExtraInputLatencyKey] = newValue }
    }

    public var extraOutputLatency: Int? {
        get { impl[kAudioSubTapExtraOutputLatencyKey] }
        set { impl[kAudioSubTapExtraOutputLatencyKey] = newValue }
    }

    public var driftCompensation: Bool? {
        get { impl[kAudioSubTapDriftCompensationKey] }
        set { impl[kAudioSubTapDriftCompensationKey] = newValue }
    }

    public var driftCompensationQuality: AudioAggregateDevice.DriftCompensationQuality? {
        get { impl[kAudioSubTapDriftCompensationQualityKey] }
        set { impl[kAudioSubTapDriftCompensationQualityKey] = newValue }
    }
}
