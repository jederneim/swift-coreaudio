// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

public nonisolated struct AudioDevice: Sendable, Identifiable {
    private let impl: CoreAudio.AudioHardwareDevice

    public typealias ID = AudioDeviceID
    public var id: ID { impl.id }
    public init(id: ID) {
        self.impl = .init(id: id)
    }
}

extension AudioDevice: Equatable {
    public static func == (_ lhs: Self, _ rhs: Self) -> Bool {
        return lhs.id == rhs.id
    }
}

extension AudioDevice: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
}

extension AudioDevice {
    public nonisolated enum TransportType: Sendable, Equatable, Hashable {
        case unknown
        case builtIn
        case aggregate
        case virtual
        case pci
        case usb
        case fireWire
        case bluetooth
        case bluetoothLE
        case hdmi
        case displayPort
        case airPlay
        case avb
        case thunderbolt
        case continuityCaptureWired
        case continuityCaptureWireless

        case undefined(UInt32)
    }
}

extension AudioDevice.TransportType: RawRepresentable {
    public init(rawValue: UInt32) {
        switch rawValue {
        case kAudioDeviceTransportTypeUnknown: self = .unknown
        case kAudioDeviceTransportTypeBuiltIn: self = .builtIn
        case kAudioDeviceTransportTypeAggregate: self = .aggregate
        case kAudioDeviceTransportTypeVirtual: self = .virtual
        case kAudioDeviceTransportTypePCI: self = .pci
        case kAudioDeviceTransportTypeUSB: self = .usb
        case kAudioDeviceTransportTypeFireWire: self = .fireWire
        case kAudioDeviceTransportTypeBluetooth: self = .bluetooth
        case kAudioDeviceTransportTypeBluetoothLE: self = .bluetoothLE
        case kAudioDeviceTransportTypeHDMI: self = .hdmi
        case kAudioDeviceTransportTypeDisplayPort: self = .displayPort
        case kAudioDeviceTransportTypeAirPlay: self = .airPlay
        case kAudioDeviceTransportTypeAVB: self = .avb
        case kAudioDeviceTransportTypeThunderbolt: self = .thunderbolt
        case kAudioDeviceTransportTypeContinuityCaptureWired: self = .continuityCaptureWired
        case kAudioDeviceTransportTypeContinuityCaptureWireless: self = .continuityCaptureWireless

        default: self = .undefined(rawValue)
        }
    }

    public var rawValue: UInt32 {
        switch self {
        case .unknown: return kAudioDeviceTransportTypeUnknown
        case .builtIn: return kAudioDeviceTransportTypeBuiltIn
        case .aggregate: return kAudioDeviceTransportTypeAggregate
        case .virtual: return kAudioDeviceTransportTypeVirtual
        case .pci: return kAudioDeviceTransportTypePCI
        case .usb: return kAudioDeviceTransportTypeUSB
        case .fireWire: return kAudioDeviceTransportTypeFireWire
        case .bluetooth: return kAudioDeviceTransportTypeBluetooth
        case .bluetoothLE: return kAudioDeviceTransportTypeBluetoothLE
        case .hdmi: return kAudioDeviceTransportTypeHDMI
        case .displayPort: return kAudioDeviceTransportTypeDisplayPort
        case .airPlay: return kAudioDeviceTransportTypeAirPlay
        case .avb: return kAudioDeviceTransportTypeAVB
        case .thunderbolt: return kAudioDeviceTransportTypeThunderbolt
        case .continuityCaptureWired: return kAudioDeviceTransportTypeContinuityCaptureWired
        case .continuityCaptureWireless: return kAudioDeviceTransportTypeContinuityCaptureWireless

        case .undefined(let rawValue): return rawValue
        }
    }
}

// Property accessors (getters)
extension AudioDevice {
    private static func unknownAsNil<R>(
        _ body: () throws -> R?
    ) throws -> R? {
        do {
            return try body()
        } catch (let error as CoreAudio.AudioHardwareError) {
            if error.error == kAudioHardwareUnknownPropertyError {
                return nil
            }
            throw error
        }
    }

    public var name: String { get throws {
        return try impl.name
    }}

    // `index` is 0-based.
    public func channelName(
        at index: Int,
        of direction: AudioStreamDirection
    ) throws -> String {
        guard let _index = UInt32(exactly: index), _index < UInt32.max else {
            throw AudioHardwareError(kAudioHardwareUnsupportedOperationError)
        }

        var data = try impl.propertyData(address: .init(
            mSelector: kAudioObjectPropertyElementName,
            mScope: direction.scope,
            mElement: _index + 1
        ))
        guard data.count == MemoryLayout<CFString>.size else {
            throw AudioHardwareError(kAudioHardwareUnspecifiedError)
        }

        return data.withUnsafeMutableBytes {
            $0.withMemoryRebound(to: CFString.self) {
                $0.baseAddress!.move()
            }
        } as String
    }

    public static let defaultConfigurationApplication = "com.apple.audio.AudioMIDISetup"
    public var configurationApplication: String { get throws {
        return try impl.configurationApplication
    }}

    public var deviceUID: String { get throws {
        return try impl.uid
    }}

    public var modelUID: String? { get throws {
        return try Self.unknownAsNil { try impl.modelUID }
    }}

    public var transportType: TransportType { get throws {
        return .init(rawValue: try impl.transportType)
    }}

    public var relatedDevices: [AudioDevice] { get throws {
        return try impl.relatedDevices.map { .init(id: $0.id) }
    }}

    public var clockDomain: UInt32 { get throws {
        return try impl.clockDomain
    }}

    public var isAlive: Bool { get throws {
        return try impl.isAlive
    }}

    public var isRunning: Bool { get throws {
        return try impl.isRunning
    }}

    public func canBeDefault(of direction: AudioStreamDirection) throws -> Bool {
        return try Self.unknownAsNil {
            switch direction {
            case .input: return try impl.canBeDefaultInputDevice
            case .output: return try impl.canBeDefaultOutputDevice
            }
        } ?? false
    }

    // kAudioDevicePropertyDeviceCanBeDefaultSystemDevice

    public func latency(of direction: AudioStreamDirection) throws -> Int {
        switch direction {
        case .input: return try impl.inputLatency
        case .output: return try impl.outputLatency
        }
    }

    public func streams(of direction: AudioStreamDirection) throws -> [Stream] {
        // Most devices have only one stream per direction.
        return try impl.streams
            .filter { try $0.direction == direction.rawValue }
            .map { .init(id: $0.id) }
            .sorted { try $0.startingChannel < $1.startingChannel }
    }

    // kAudioObjectPropertyControlList

    public func safetyOffset(of direction: AudioStreamDirection) throws -> Int {
        switch direction {
        case .input: return try impl.inputSafetyOffset
        case .output: return try impl.outputSafetyOffset
        }
    }

    public var nominalSampleRate: AudioSampleRate? { get throws {
        return .init(rawValue: try impl.nominalSampleRate)
    }}

    public var availableSampleRates: [AudioSampleRate] { get throws {
        return AudioSampleRate
            .convert(from: try impl.availableNominalSampleRates)
            .sorted()
    }}

    public var iconURL: URL? { get throws {
        return try impl.icon
    }}

    public var isHidden: Bool { get throws {
        return try impl.isHidden
    }}

    // The returned channel numbers are 0-based.
    public func preferredChannelsForStereo(
        of direction: AudioStreamDirection
    ) throws -> (left: Int, right: Int)? {
        return try Self.unknownAsNil {
            let rawValue: [UInt32]
            switch direction {
            case .input: rawValue = try impl.preferredInputChannelsForStereo
            case .output: rawValue = try impl.preferredOutputChannelsForStereo
            }

            guard rawValue.count == 2,
                  rawValue[0] >= 1, rawValue[1] >= 1
            else {
                throw AudioHardwareError(kAudioHardwareUnspecifiedError)
            }
            guard let left = Int(exactly: rawValue[0] - 1),
                  let right = Int(exactly: rawValue[1] - 1)
            else {
                throw AudioHardwareError(kAudioHardwareUnsupportedOperationError)
            }

            return (left: left, right: right)
        }
    }

    public func preferredChannelLayout(
        of direction: AudioStreamDirection
    ) throws -> [AudioChannelDescription?]? {
        return try Self.unknownAsNil {
            let rawValue = try impl.propertyData(address: .init(
                mSelector: kAudioDevicePropertyPreferredChannelLayout,
                mScope: direction.scope,
                mElement: kAudioObjectPropertyElementMain
            ))

            return AudioChannelLayout(rawValue: rawValue)?.descriptions
        }
    }

    // kAudioDevicePropertyPlugIn

    public var isRunningSomewhere: Bool { get throws {
        return try impl.isRunningInAProcess
    }}

    // Aggregate devices do not support hog mode.
    public var hogModePID: pid_t? { get throws {
        return try Self.unknownAsNil {
            let pid = try impl.hogModePID
            guard pid != -1 else {
                return nil
            }
            return pid
        }
    }}

    // See also `usesVariableBufferSizes` and `largestVariableBufferSize`.
    public var bufferSize: Int { get throws {
        return try impl.bufferFrameSize
    }}

    public var usesVariableBufferSizes: Bool { get throws {
        return try impl.usesVariableBufferFrameSizes
    }}

    public var largestVariableBufferSize: Int { get throws {
        return try impl.largestVariableBufferFrameSize
    }}

    public var bufferSizeRange: ClosedRange<Int> {
        get throws {
            let rawValue = try impl.bufferFrameSizeRange

            guard let value = ClosedRange<Int>(audioValueRange: rawValue) else {
                throw AudioHardwareError(kAudioHardwareUnspecifiedError)
            }
            guard let bufferSizeRange = value.clampedToPositive() else {
                throw AudioHardwareError(kAudioHardwareUnspecifiedError)
            }
            return bufferSizeRange
        }
    }

    public var ioCycleUsage: Float { get throws {
        return try impl.ioCycleUsage
    }}

    public func streamConfiguration(of direction: AudioStreamDirection) throws -> [AudioBuffer] {
        switch direction {
        case .input: return try impl.inputStreamConfiguration
        case .output: return try impl.outputStreamConfiguration
        }
    }

    // kAudioDevicePropertyIOProcStreamUsage

    public var actualSampleRate: Double { get throws {
        return try impl.actualSampleRate
    }}

    public var clockDevice: String { get throws {
        return try impl.clock.uid // XXX
    }}

    public var workgroup: WorkGroup { get throws {
        return try impl.workgroup
    }}

    // This is valid only for physical devices.
    public func isMutedBySystem(of direction: AudioStreamDirection) throws -> Bool {
        switch direction {
        case .input: return try impl.isProcessInputMuted
        case .output: return try impl.isProcessOutputMuted
        }
    }

    // This is valid only for aggregate devices.
    public var composition: AudioAggregateDevice.Description? { get throws {
        return try Self.unknownAsNil {
            let dictionary = try CoreAudio.AudioHardwareAggregateDevice(id: id).composition
            return .init(audioDictionary: dictionary)
        }
    }}
}

// Property accessors (setters)
extension AudioDevice {
    public func setSampleRate(to newSampleRate: AudioSampleRate) throws {
        try impl.setNominalSampleRate(newSampleRate.rawValue)
    }

    public func toggleHogMode() throws -> pid_t? {
        let pid = try impl.toggleHogMode()
        guard pid != -1 else {
            return nil
        }
        return pid
    }

    public func setBufferSize(to newBufferSize: Int) throws {
        try impl.setBufferFrameSize(newBufferSize)
    }
}

// Property change notifications
extension AudioDevice {
    public enum Notification: Sendable, Equatable, Hashable {
        case notificationStarted
        case nameChanged
        case configurationApplicationChanged
        case transportTypeChanged
        case relatedDevicesChanged
        case clockDomainChanged
        case alivenessChanged
        case streamingStateChanged
        case latencyChanged
        case streamsChanged
        case safetyOffsetChanged
        case nominalSampleRateChanged
        case availableNominalSampleRatesChanged
        case iconChanged
        case visibilityChanged
        case preferredChannelsForStereoChanged
        case preferredChannelLayoutChanged
        case deviceHasChanged
        case ioStoppedAbnormally
        case bufferSizeChanged
        case bufferSizeRangeChanged
        case variableBufferFrameSizeUsageChanged
        case streamConfigurationChanged
        case clockDeviceChanged

        init?(rawValue: AudioObject.Notification) {
            switch rawValue.address.mSelector {
            case kAudioObjectPropertySelectorWildcard:
                self = .notificationStarted
            case kAudioObjectPropertyName:
                self = .nameChanged
            case kAudioDevicePropertyConfigurationApplication:
                self = .configurationApplicationChanged
            case kAudioDevicePropertyTransportType:
                self = .transportTypeChanged
            case kAudioDevicePropertyRelatedDevices:
                self = .relatedDevicesChanged
            case kAudioDevicePropertyClockDomain:
                self = .clockDomainChanged
            case kAudioDevicePropertyDeviceIsAlive:
                self = .alivenessChanged
            case kAudioDevicePropertyDeviceIsRunning:
                self = .streamingStateChanged
            case kAudioDevicePropertyLatency:
                self = .latencyChanged
            case kAudioDevicePropertyStreams:
                self = .streamsChanged
            case kAudioDevicePropertySafetyOffset:
                self = .safetyOffsetChanged
            case kAudioDevicePropertyNominalSampleRate:
                self = .nominalSampleRateChanged
            case kAudioDevicePropertyAvailableNominalSampleRates:
                self = .availableNominalSampleRatesChanged
            case kAudioDevicePropertyIcon:
                self = .iconChanged
            case kAudioDevicePropertyIsHidden:
                self = .visibilityChanged
            case kAudioDevicePropertyPreferredChannelsForStereo:
                self = .preferredChannelsForStereoChanged
            case kAudioDevicePropertyPreferredChannelLayout:
                self = .preferredChannelLayoutChanged
            case kAudioDevicePropertyDeviceHasChanged:
                self = .deviceHasChanged
            case kAudioDevicePropertyIOStoppedAbnormally:
                self = .ioStoppedAbnormally
            case kAudioDevicePropertyBufferFrameSize:
                self = .bufferSizeChanged
            case kAudioDevicePropertyBufferFrameSizeRange:
                self = .bufferSizeRangeChanged
            case kAudioDevicePropertyUsesVariableBufferFrameSizes:
                self = .variableBufferFrameSizeUsageChanged
            case kAudioDevicePropertyStreamConfiguration:
                self = .streamConfigurationChanged
            case kAudioDevicePropertyClockDevice:
                self = .clockDeviceChanged
            default:
                return nil
            }
        }
    }

    public typealias Notifications = AsyncCompactMapSequence<
        AsyncStream<AudioObject.Notification>,
        Notification
    >
    public var notifications: Notifications {
        get async throws {
            return try await AudioObject
                .notifications(for: id)
                .compactMap { .init(rawValue: $0) }
        }
    }
}

// Convenience methods
extension AudioDevice {
    public func channelCount(of direction: AudioStreamDirection) throws -> Int {
        let streams = try self.streams(of: direction)
        return try streams.reduce(0) {
            // Count unsupported streams as well.
            let _stream = CoreAudio.AudioHardwareStream(id: $1.id)
            let _virtualFormat = try _stream.virtualFormat
            let channelCount = Int(exactly: _virtualFormat.mChannelsPerFrame)
            guard let channelCount else {
                throw AudioHardwareError(kAudioHardwareUnsupportedOperationError)
            }
            return $0 + channelCount
        }
    }
}
