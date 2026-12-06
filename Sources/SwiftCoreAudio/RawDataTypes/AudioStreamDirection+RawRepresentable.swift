// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

extension AudioStreamDirection: RawRepresentable {
    public var rawValue: CoreAudio.AudioHardwareDirection {
        switch self {
        case .input: return .input
        case .output: return .output
        }
    }

    public init?(rawValue: CoreAudio.AudioHardwareDirection) {
        switch rawValue {
        case .input: self = .input
        case .output: self = .output
        default: return nil
        }
    }
}

extension AudioStreamDirection {
    var scope: AudioObjectPropertyScope {
        switch self {
        case .input: return kAudioObjectPropertyScopeInput
        case .output: return kAudioObjectPropertyScopeOutput
        }
    }
}
