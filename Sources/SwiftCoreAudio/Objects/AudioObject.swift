// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

// Bridging helpers
extension ClosedRange<Int> {
    init?(audioValueRange: AudioValueRange) {
        guard audioValueRange.mMinimum <= audioValueRange.mMaximum else {
            return nil
        }
        guard
            audioValueRange.mMinimum <= Float64(Int.max) &&
            audioValueRange.mMaximum >= Float64(Int.min)
        else {
            return nil
        }

        let minimum = Int(exactly: audioValueRange.mMinimum.rounded(.up)) ?? Int.min
        let maximum = Int(exactly: audioValueRange.mMaximum.rounded(.down)) ?? Int.max
        guard minimum <= maximum else {
            return nil
        }

        self = minimum...maximum
    }

    func clampedToPositive() -> ClosedRange<Int>? {
        guard self.upperBound >= 1 else {
            return nil
        }
        return self.clamped(to: 1...Int.max)
    }
}
