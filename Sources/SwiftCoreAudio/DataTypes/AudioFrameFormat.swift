// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import Foundation

public struct AudioFrameFormat: Sendable, Hashable {
    public var channelCount: Int
    public var sampleFormat: AudioSampleFormat

    public init?(channelCount: Int, sampleFormat: AudioSampleFormat) {
        guard channelCount > 0 && channelCount <= Int.max / sampleFormat.sampleSize else {
            return nil
        }

        self.channelCount = channelCount
        self.sampleFormat = sampleFormat
    }
}

extension AudioFrameFormat {
    public var frameSize: Int {
        return sampleFormat.sampleSize * channelCount
    }
}

extension AudioFrameFormat: Comparable {
    private static func compare(_ lhs: Self, _ rhs: Self) -> ComparisonResult {
        if lhs.channelCount != rhs.channelCount {
            return lhs.channelCount < rhs.channelCount ? .orderedAscending : .orderedDescending
        } else if lhs.sampleFormat != rhs.sampleFormat {
            return lhs.sampleFormat < rhs.sampleFormat ? .orderedAscending : .orderedDescending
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
        public typealias Compared = AudioFrameFormat
        public var order: SortOrder

        public func compare(_ lhs: Compared, _ rhs: Compared) -> ComparisonResult {
            switch order {
            case .forward: return Compared.compare(lhs, rhs)
            case .reverse: return Compared.compare(rhs, lhs)
            }
        }
    }
}

extension AudioFrameFormat: CustomDebugStringConvertible {
    public var debugDescription: String {
        return "\(channelCount)ch \(sampleFormat)"
    }
}
