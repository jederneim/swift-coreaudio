// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio
import CoreAudio

// Note that `callback` is called on the I/O thread.
final class AudioProcessor: AudioSession.Processor, @unchecked Sendable {
    var callback: AudioIOProc.Callback { _callback }

    init() {
        // Nothing to do.
    }

    func setup(_ device: AudioHardwareDevice) throws {
        // Nothing to do.
    }

    func cleanup() {
        // Nothing to do.
    }

    private func _callback(
        _ now: UnsafePointer<AudioTimeStamp>,
        _ inputBuffers: UnsafeBufferPointer<AudioBuffer>,
        _ inputTime: UnsafePointer<AudioTimeStamp>,
        _ outputBuffers: UnsafeMutableBufferPointer<AudioBuffer>,
        _ outputTime: UnsafePointer<AudioTimeStamp>
    ) {
        guard inputBuffers.count > 0, outputBuffers.count > 0 else {
            return
        }

        let inputBuffer = UnsafeBufferPointer<Float>(inputBuffers[0])
        let outputBuffer = UnsafeMutableBufferPointer<Float>(outputBuffers[0])

        let inputChannelCount = Int(inputBuffers[0].mNumberChannels)
        let outputChannelCount = Int(outputBuffers[0].mNumberChannels)
        let channelCount = min(inputChannelCount, outputChannelCount)

        let inputFrameCount = inputBuffer.count / inputChannelCount
        let outputFrameCount = outputBuffer.count / outputChannelCount
        let frameCount = min(inputFrameCount, outputFrameCount)

        for i in 0..<frameCount {
            for ch in 0..<channelCount {
                outputBuffer[i * outputChannelCount + ch] = inputBuffer[i * inputChannelCount + ch]
            }
        }
    }
}
