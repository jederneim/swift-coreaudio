// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

extension AudioSampleRate: RawRepresentable {
    public var rawValue: Float64 { Float64(value) }

    public init?(rawValue: Float64) {
        guard let rate = Int(exactly: rawValue) else {
            return nil
        }

        self.init(value: rate)
    }
}

extension AudioSampleRate {
    static var allSampleRates: Set<Self> {
        var allSampleRates = Set<Self>()
        for exponent in 0...Self.maxExponent {
            for base in Self.Base.allCases {
                allSampleRates.insert(.init(base: base, exponent: exponent)!)
            }
        }
        return allSampleRates
    }

    static func convert(from rawValue: AudioValueRange) -> Set<Self> {
        do {
            let sampleRates = Self.allSampleRates
            guard let value = ClosedRange<Int>(audioValueRange: rawValue) else {
                throw AudioHardwareError(kAudioHardwareUnspecifiedError)
            }
            guard let sampleRateRange = value.clampedToPositive() else {
                throw AudioHardwareError(kAudioHardwareUnspecifiedError)
            }

            var containedSampleRates = Set<Self>()
            for sampleRate in sampleRates {
                if sampleRateRange.contains(sampleRate.value) {
                    containedSampleRates.insert(sampleRate)
                }
            }
            return containedSampleRates
        } catch {
            return .init()
        }
    }

    static func convert(from rawValues: [AudioValueRange]) -> Set<Self> {
        var containedSampleRates = Set<Self>()
        for rawValue in rawValues {
            containedSampleRates.formUnion(convert(from: rawValue))
        }
        return containedSampleRates
    }
}
