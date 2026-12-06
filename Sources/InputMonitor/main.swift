// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import SwiftCoreAudio
import Foundation

signal(SIGINT, SIG_IGN)

let interruptSignalSource = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
interruptSignalSource.setEventHandler
{
    exit(0)
}
interruptSignalSource.resume()

guard let devices = try? selectDevices() else {
    exit(1)
}

let processor = AudioProcessor()
let sessionManager = AudioSessionManager(
    processor: processor,
    input: devices.input,
    output: devices.output
)

do {
    try sessionManager.start()
} catch {
    print("error: failed to start session")
    exit(1)
}

RunLoop.main.run()
