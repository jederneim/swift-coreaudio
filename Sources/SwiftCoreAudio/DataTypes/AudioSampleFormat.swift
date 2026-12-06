// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

// https://developer.apple.com/library/archive/documentation/MusicAudio/Reference/CAFSpec/CAF_spec/CAF_spec.html
// Big-endian formats are not supported.
public enum AudioSampleFormat: Sendable, Hashable, Comparable {
    // Please keep these cases sorted by the following keys:
    //   1. validBits
    //   2. float > int
    //   3. sampleSize
    case int16
    case int24
    case int24_32
    case int32
    case float32
    case float64
}

extension AudioSampleFormat {
    public var validBits: Int {
        switch self {
        case .int16: return 16
        case .int24: return 24
        case .int24_32: return 24
        case .int32: return 32
        case .float32: return 32
        case .float64: return 64
        }
    }

    public var isFloat: Bool {
        switch self {
        case .float32, .float64: return true
        default: return false
        }
    }

    public var sampleSize: Int {
        switch self {
        case .int16: return 2
        case .int24: return 3
        case .int24_32: return 4
        case .int32: return 4
        case .float32: return 4
        case .float64: return 8
        }
    }

    public init?(validBits: Int, isFloat: Bool, sampleSize: Int) {
        switch (validBits, isFloat, sampleSize) {
        case (16, false, 2): self = .int16
        case (24, false, 3): self = .int24
        case (24, false, 4): self = .int24_32
        case (32, false, 4): self = .int32
        case (32, true, 4): self = .float32
        case (64, true, 8): self = .float64
        default: return nil
        }
    }
}

extension AudioSampleFormat: CustomDebugStringConvertible {
    public var debugDescription: String {
        return
            "\(isFloat ? "f" : "i")" +
            "\(validBits)" +
            "\(validBits == sampleSize * 8 ? "" : "_\(sampleSize * 8)")"
    }
}
