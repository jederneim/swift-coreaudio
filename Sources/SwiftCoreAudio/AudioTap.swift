// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

public struct AudioTap: ~Copyable {
    public let tap: AudioHardwareTap

    public typealias Description = CATapDescription

    public init(description: Description) throws {
        var id = AudioObjectID(kAudioObjectUnknown)
        let status = AudioHardwareCreateProcessTap(description, &id)
        guard status == kAudioHardwareNoError else {
            throw AudioHardwareError(status)
        }
        self.tap = .init(id: id)
    }

    deinit {
        AudioHardwareDestroyProcessTap(tap.id)
    }
}
