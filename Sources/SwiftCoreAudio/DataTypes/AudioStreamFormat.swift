// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import Foundation

// `AudioStreamFormat` supports only commonly used formats.
public struct AudioStreamFormat: Hashable, Sendable {
    public let sampleRate: AudioSampleRate
    public let frameFormat: AudioFrameFormat
}

// Shortcuts
extension AudioStreamFormat {
    public var channelCount: Int { frameFormat.channelCount }
    public var sampleFormat: AudioSampleFormat { frameFormat.sampleFormat }
    public var frameSize: Int { frameFormat.frameSize }

    public var validBits: Int { sampleFormat.validBits }
    public var isFloat: Bool { sampleFormat.isFloat }
    public var sampleSize: Int { sampleFormat.sampleSize }
}

extension AudioStreamFormat {
    public init?(
        sampleRate: AudioSampleRate,
        channelCount: Int,
        sampleFormat: AudioSampleFormat
    ) {
        let frameFormat = AudioFrameFormat(
            channelCount: channelCount,
            sampleFormat: sampleFormat
        )
        guard let frameFormat else {
            return nil
        }

        self.init(sampleRate: sampleRate, frameFormat: frameFormat)
    }

    public init?(
        sampleRate: Int,
        channelCount: Int,
        sampleFormat: AudioSampleFormat
    ) {
        let sampleRate = AudioSampleRate(value: sampleRate)
        guard let sampleRate  else {
            return nil
        }

        self.init(
            sampleRate: sampleRate,
            channelCount: channelCount,
            sampleFormat: sampleFormat
        )
    }
}

extension AudioStreamFormat: Comparable {
    private static func compare(_ lhs: Self, _ rhs: Self) -> ComparisonResult {
        if lhs.sampleRate != rhs.sampleRate {
            return lhs.sampleRate < rhs.sampleRate ? .orderedAscending : .orderedDescending
        } else if lhs.frameFormat != rhs.frameFormat {
            return lhs.frameFormat < rhs.frameFormat ? .orderedAscending : .orderedDescending
        }
        return .orderedSame
    }

    public static func < (_ lhs: Self, _ rhs: Self) -> Bool {
        switch Self.compare(lhs, rhs) {
        case .orderedAscending: return true
        default: return false
        }
    }

    public struct SortComparator: Foundation.SortComparator {
        public typealias Compared = AudioStreamFormat
        public var order: SortOrder

        public func compare(_ lhs: Compared, _ rhs: Compared) -> ComparisonResult {
            switch order {
            case .forward: return Compared.compare(lhs, rhs)
            case .reverse: return Compared.compare(rhs, lhs)
            }
        }
    }
}

extension AudioStreamFormat: CustomDebugStringConvertible {
    public var debugDescription: String {
        return "\(channelCount)ch \(sampleFormat) \(sampleRate)"
    }
}
