// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

extension AudioStreamFormat: RawRepresentable {
    public var rawValue: AudioStreamBasicDescription {
        let flags = LinearPCMFormatFlags([isFloat ? .float : .signedInteger, .packed])

        return AudioStreamBasicDescription(
            mSampleRate: sampleRate.rawValue,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: flags.rawValue,
            mBytesPerPacket: UInt32(frameSize),
            mFramesPerPacket: 1,
            mBytesPerFrame: UInt32(frameSize),
            mChannelsPerFrame: UInt32(channelCount),
            mBitsPerChannel: UInt32(validBits),
            mReserved: 0
        )
    }

    public init?(rawValue: AudioStreamBasicDescription) {
        guard let sampleRate = AudioSampleRate(rawValue: rawValue.mSampleRate),
              rawValue.mFormatID == kAudioFormatLinearPCM,
              rawValue.mFramesPerPacket == 1,
              rawValue.mChannelsPerFrame != 0,
              rawValue.mBytesPerFrame % rawValue.mChannelsPerFrame == 0,
              rawValue.mBytesPerPacket == rawValue.mBytesPerFrame
        else {
            return nil
        }
        let channelCount = Int(rawValue.mChannelsPerFrame)

        // `flags.isAlignedHigh` is unreliable.
        let flags = LinearPCMFormatFlags(rawValue: rawValue.mFormatFlags)
        guard (flags.isFloat != flags.isSignedInteger),  // mutually exclusive
              !flags.isBigEndian,
              !flags.isNonInterleaved,
              flags.sampleFraction == 0
        else {
            return nil
        }

        let sampleFormat = AudioSampleFormat(
            validBits: Int(rawValue.mBitsPerChannel),
            isFloat: flags.isFloat,
            sampleSize: Int(rawValue.mBytesPerFrame / rawValue.mChannelsPerFrame)
        )
        guard let sampleFormat else {
            return nil
        }

        let frameFormat = AudioFrameFormat(
            channelCount: channelCount,
            sampleFormat: sampleFormat
        )
        guard let frameFormat else {
            return nil
        }

        self.sampleRate = sampleRate
        self.frameFormat = frameFormat
    }
}

private struct LinearPCMFormatFlags: OptionSet {
    typealias RawValue = AudioFormatFlags
    private let _rawValue: RawValue

    // The wildcard value is not handled, and the all-clear flag is ignored.
    init(rawValue: RawValue) {
        self._rawValue = rawValue
    }

    // However, proper raw values are still generated.
    var rawValue: RawValue {
        let rawValue = _rawValue & ~kAudioFormatFlagsAreAllClear
        return rawValue != 0 ? rawValue : kAudioFormatFlagsAreAllClear
    }

    // Fixed-point values are not supported.
    // This property only exists to check that the value is not fixed-point, so it has no setter.
    var sampleFraction: UInt32 {
        return (rawValue & kLinearPCMFormatFlagsSampleFractionMask)
            >> kLinearPCMFormatFlagsSampleFractionShift
    }

    static let float = Self(rawValue: kLinearPCMFormatFlagIsFloat)
    static let bigEndian = Self(rawValue: kLinearPCMFormatFlagIsBigEndian)
    static let signedInteger = Self(rawValue: kLinearPCMFormatFlagIsSignedInteger)
    static let packed = Self(rawValue: kLinearPCMFormatFlagIsPacked)
    static let alignedHigh = Self(rawValue: kLinearPCMFormatFlagIsAlignedHigh)
    static let nonInterleaved = Self(rawValue: kLinearPCMFormatFlagIsNonInterleaved)
    static let nonMixable = Self(rawValue: kLinearPCMFormatFlagIsNonMixable)

    var isFloat: Bool { contains(.float) }
    var isBigEndian: Bool { contains(.bigEndian) }
    var isSignedInteger: Bool { contains(.signedInteger) }
    var isPacked: Bool { contains(.packed) }
    var isAlignedHigh: Bool { contains(.alignedHigh) }
    var isNonInterleaved: Bool { contains(.nonInterleaved) }
    var isNonMixable: Bool { contains(.nonMixable) }
}

extension AudioStreamFormat {
    static func convert(
        _ rawValues: [AudioStreamRangedDescription]
    ) -> [AudioSampleRate: [AudioFrameFormat]] {
        var map = [AudioSampleRate: [AudioFrameFormat]]()
        for rawValue in rawValues {
            let sampleRates: Set<AudioSampleRate>
                = AudioSampleRate.convert(from: rawValue.mSampleRateRange)
            for sampleRate in sampleRates {
                var _format = rawValue.mFormat
                _format.mSampleRate = sampleRate.rawValue
                guard let format = Self(rawValue: _format) else {
                    continue
                }
                if var formats = map[sampleRate] {
                    formats.append(format.frameFormat)
                    map[sampleRate] = formats
                } else {
                    map[sampleRate] = [format.frameFormat]
                }
            }
        }
        return map
    }
}
