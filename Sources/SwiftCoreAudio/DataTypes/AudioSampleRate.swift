// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

// `AudioSampleRate` supports only commonly used sample rates:
// {44100, 48000} * 2^exponent (where exponent is in 0...maxExponent)
public struct AudioSampleRate: Sendable {
    public enum Base: Int, CaseIterable, Sendable {
        case base44100 = 44100
        case base48000 = 48000
    }

    public static let maxExponent = 5

    public let base: Base
    public let exponent: Int

    public var multiplier: Int { 1 << exponent }
    public var value: Int { base.rawValue * multiplier }

    public init?(base: Base, exponent: Int) {
        guard 0 <= exponent && exponent <= Self.maxExponent else {
            return nil
        }

        self.base = base
        self.exponent = exponent
    }
}

extension AudioSampleRate {
    public init?(value: Int) {
        var base: Base? = nil
        var multiplier: Int? = nil
        for baseSampleRate in Base.allCases {
            if value.isMultiple(of: baseSampleRate.rawValue) {
                base = baseSampleRate
                multiplier = value / baseSampleRate.rawValue
                break
            }
        }
        guard let base, let multiplier else {
            return nil
        }

        guard multiplier.nonzeroBitCount == 1 else {
            return nil
        }
        let exponent = multiplier.trailingZeroBitCount

        self.init(base: base, exponent: exponent)
    }
}

extension AudioSampleRate {
    public static var min: AudioSampleRate {
        return .init(base: .base44100, exponent: 0)!
    }

    public static var max: AudioSampleRate {
        return .init(base: .base48000, exponent: maxExponent)!
    }
}

extension AudioSampleRate: Hashable {
    public func hash(into hasher: inout Hasher) {
        hasher.combine(value)
    }
}

extension AudioSampleRate: Equatable {
    public static func == (_ lhs: Self, _ rhs: Self) -> Bool {
        return lhs.value == rhs.value
    }
}

extension AudioSampleRate: Comparable {
    public static func < (_ lhs: Self, _ rhs: Self) -> Bool {
        return lhs.value < rhs.value
    }
}

extension AudioSampleRate: CustomDebugStringConvertible {
    public var debugDescription: String {
        return "\(Double(value) / 1000)kHz"
    }
}
