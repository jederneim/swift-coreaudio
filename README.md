# SwiftCoreAudio

A small Swift library that complements the Core Audio HAL API on macOS.

Since macOS 15, Core Audio has provided Swift classes such as `AudioHardwareSystem` and
`AudioHardwareDevice`. Use them directly to enumerate devices and to access their properties.
This library extends those classes with what they lack:

- **`AudioIOProc`**: a closure-based I/O callback that stops streaming from the I/O thread and
  waits until it has actually stopped.
- **`propertyChanges()`**: property change notifications as an `AsyncStream`.
- **`AudioAggregateDevice`**: an owned aggregate device with typed descriptions instead of
  `[String: Any]`.
- **`AudioTap`**: an owned process tap.

## Requirements

- macOS 27 or later
- Swift 6.4 or later

## Installation

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/jederneim/swift-coreaudio.git", branch: "main"),
],
```

Then add the product to your target:

```swift
.product(name: "SwiftCoreAudio", package: "swift-coreaudio"),
```

## Usage

The examples below assume the following imports:

```swift
import CoreAudio
import SwiftCoreAudio
```

### Performing I/O

```swift
guard let device = try AudioHardwareSystem.shared.defaultOutputDevice else {
    return
}

let ioProc = try device.makeIOProc { now, inputBuffers, inputTime, outputBuffers, outputTime in
    for buffer in outputBuffers {
        // Fill the buffer with silence.
        if let data = buffer.mData {
            memset(data, 0, Int(buffer.mDataByteSize))
        }
    }
}

try ioProc.start()
try await Task.sleep(for: .seconds(1))
ioProc.stop()
```

- The callback runs on a real-time thread. It must not block, allocate memory, or take locks.
- `stop()` blocks until streaming has stopped. This normally takes a few I/O cycles, but may take
  10 seconds or longer if the device does not respond. Do not call it from the callback.
- Call `stop()` before releasing an `AudioIOProc`.
- `AudioIOProc` is not thread-safe.
- The callback and everything it captures may stay alive for about a second after the
  `AudioIOProc` is released. If the device did not respond to `stop()`, they are intentionally
  leaked, because the I/O thread might still use them.

### Observing property changes

```swift
for await address in try await AudioHardwareSystem.shared.propertyChanges() {
    switch address.mSelector {
    case kAudioObjectPropertySelectorWildcard, kAudioHardwarePropertyDefaultOutputDevice:
        let device = try AudioHardwareSystem.shared.defaultOutputDevice
        print("default output device:", try device?.name ?? "none")
    default:
        break
    }
}
```

- `propertyChanges()` is available on every `AudioHardwareObject`, including devices and streams.
- The first element is always the wildcard address. Use it to read the initial state.
- The stream does not finish by itself, even if the object disappears. For a device, watch for
  `kAudioDevicePropertyDeviceIsAlive`.

### Creating an aggregate device

```swift
guard let input = try AudioHardwareSystem.shared.defaultInputDevice,
    let output = try AudioHardwareSystem.shared.defaultOutputDevice
else {
    return
}

var inputDescription = AudioAggregateDevice.SubDevice.Description()
inputDescription.uid = try input.uid
inputDescription.outputChannels = 0

var outputDescription = AudioAggregateDevice.SubDevice.Description()
outputDescription.uid = try output.uid
outputDescription.inputChannels = 0
outputDescription.driftCompensation = true

var description = AudioAggregateDevice.Description()
description.uid = "com.example.device-pair"
description.name = "Device Pair"
description.isPrivate = true
description.subDevices = [inputDescription, outputDescription]
description.mainSubDevice = inputDescription.uid

let aggregateDevice = try AudioAggregateDevice(description: description)
print(try aggregateDevice.device.name)
```

`AudioAggregateDevice` is noncopyable. The device is destroyed at the end of the value's lifetime,
so keep the value for as long as you use the device.

### Tapping the output of processes

```swift
let tapDescription = CATapDescription(stereoGlobalTapButExcludeProcesses: [])
tapDescription.isPrivate = true
let tap = try AudioTap(description: tapDescription)

var subTap = AudioAggregateDevice.SubTap.Description()
subTap.uid = try tap.tap.uid

var description = AudioAggregateDevice.Description()
description.uid = "com.example.tap"
description.name = "Tap"
description.isPrivate = true
description.tapList = [subTap]

let aggregateDevice = try AudioAggregateDevice(description: description)
```

Create an `AudioIOProc` on the aggregate device to receive the audio. Like
`AudioAggregateDevice`, `AudioTap` is noncopyable and owns the underlying tap.

### Permissions

macOS asks the user for permission to use the microphone or to capture system audio. An app must
provide `NSMicrophoneUsageDescription` or `NSAudioCaptureUsageDescription`, respectively, in its
`Info.plist`. A command-line tool normally uses the permissions of the app that launched it, such
as Terminal.

## Sample

`InputMonitor` plays the input of one device through another:

```sh
swift run InputMonitor
```

Use headphones to avoid acoustic feedback. Press Control-C to quit.

## Testing

```sh
swift test
```

Tests that need an output device are skipped by default. They play only silence. To run them:

```sh
SWIFT_COREAUDIO_HARDWARE_TESTS=1 swift test
```

## License

[Boost Software License 1.0](LICENSE_1_0.txt)
