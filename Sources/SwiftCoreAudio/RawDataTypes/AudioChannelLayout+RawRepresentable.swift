// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import CoreAudio

// The trailing array of `CoreAudio.AudioChannelLayout` is a (classic) flexible array.
// Since it cannot be represented directly in Swift, this struct serves as an intermediate
// representation.
private struct _AudioChannelLayout {
    let layoutTag: CoreAudio.AudioChannelLayoutTag
    let bitmap: CoreAudio.AudioChannelBitmap
    let descriptions: [CoreAudio.AudioChannelDescription]
}

extension _AudioChannelLayout {
    private typealias Header = CoreAudio.AudioChannelLayout
    private typealias Element = CoreAudio.AudioChannelDescription

    // The trailing array of `Header` is not a true flexible array.
    private static let headerSize = MemoryLayout<Header>.size - MemoryLayout<Element>.size
    private static let elementStride = MemoryLayout<Element>.stride

    public init?(rawValue: Data) {
        guard rawValue.count >= Self.headerSize else {
            return nil
        }

        let value = rawValue.withUnsafeBytes { (pRawValue: UnsafeRawBufferPointer) -> Self? in
            // The property data may not contain the trailing array, even though it is not a
            // true flexible array. Do not rebind it to `Header`; doing so would cause a crash
            // due to an access violation.
            var header = Header()
            withUnsafeMutableBytes(of: &header) { pHeader in
                _ = pRawValue.copyBytes(to: pHeader)
            }

            let elementCount = Int(exactly: header.mNumberChannelDescriptions)
            guard let elementCount else {
                return nil
            }

            let remainingSize = rawValue.count - Self.headerSize
            let maxElementCount = remainingSize / Self.elementStride
            let actualElementCount = min(elementCount, maxElementCount)

            let descriptions: [CoreAudio.AudioChannelDescription]
            if actualElementCount == 0 {
                descriptions = []
            } else {
                let pDescription = UnsafeBufferPointer(
                    start: pRawValue.baseAddress!
                        .advanced(by: Self.headerSize)
                        .assumingMemoryBound(to: Element.self),
                    count: actualElementCount
                )

                descriptions = .init(unsafeUninitializedCapacity: actualElementCount) {
                    for i in 0..<actualElementCount {
                        $0[i] = pDescription[i]
                    }
                    $1 = actualElementCount
                }
            }

            return .init(
                layoutTag: header.mChannelLayoutTag,
                bitmap: header.mChannelBitmap,
                descriptions: descriptions
            )
        }

        guard let value else {
            return nil
        }
        self = value
    }
}

extension AudioChannelLayout {
    // Since `AudioChannelDescription.init?(rawValue:)` is failable, this is a one-way conversion.
    public init?(rawValue: Data) {
        guard let intermediateValue = _AudioChannelLayout(rawValue: rawValue) else {
            return nil
        }

        switch intermediateValue.layoutTag {
        case kAudioChannelLayoutTag_UseChannelDescriptions:
            self.descriptions = intermediateValue.descriptions.map { .init(rawValue: $0) }

        // These cases are rarely used and have not been tested.
        case kAudioChannelLayoutTag_UseChannelBitmap:
            return nil
        default:
            return nil
        }
    }
}

extension AudioChannelDescription {
    // Merge `mChannelLabel`, `mChannelFlags`, and `mCoordinates` into a single enum.
    //
    // `CoreAudio.AudioChannelLabel` is not a simple enum.
    // It contains multiple categories defined by various groups, aliases, and ORed values.
    // Such values cannot be translated in a straightforward way.
    fileprivate init?(rawValue: CoreAudio.AudioChannelDescription) {
        switch rawValue.mChannelLabel {
        case kAudioChannelLabel_Unknown: self = .unknown
        case kAudioChannelLabel_Unused: self = .unused
        case kAudioChannelLabel_UseCoordinates: self = .coordinates(.init(rawValue: rawValue))

        case kAudioChannelLabel_Left: self = .name(.left)
        case kAudioChannelLabel_Right: self = .name(.right)
        case kAudioChannelLabel_Center: self = .name(.center)
        case kAudioChannelLabel_LFEScreen: self = .name(.lfeScreen)
        case kAudioChannelLabel_LeftSurround: self = .name(.leftSurround)
        case kAudioChannelLabel_RightSurround: self = .name(.rightSurround)
        case kAudioChannelLabel_LeftCenter: self = .name(.leftCenter)
        case kAudioChannelLabel_RightCenter: self = .name(.rightCenter)
        case kAudioChannelLabel_CenterSurround: self = .name(.centerSurround)
        case kAudioChannelLabel_LeftSurroundDirect: self = .name(.leftSurroundDirect)
        case kAudioChannelLabel_RightSurroundDirect: self = .name(.rightSurroundDirect)
        case kAudioChannelLabel_TopCenterSurround: self = .name(.topCenterSurround)
        case kAudioChannelLabel_VerticalHeightLeft: self = .name(.verticalHeightLeft)
        case kAudioChannelLabel_VerticalHeightCenter: self = .name(.verticalHeightCenter)
        case kAudioChannelLabel_VerticalHeightRight: self = .name(.verticalHeightRight)

        case kAudioChannelLabel_TopBackLeft: self = .name(.topBackLeft)
        case kAudioChannelLabel_TopBackCenter: self = .name(.topBackCenter)
        case kAudioChannelLabel_TopBackRight: self = .name(.topBackRight)

        case kAudioChannelLabel_RearSurroundLeft: self = .name(.rearSurroundLeft)
        case kAudioChannelLabel_RearSurroundRight: self = .name(.rearSurroundRight)
        case kAudioChannelLabel_LeftWide: self = .name(.leftWide)
        case kAudioChannelLabel_RightWide: self = .name(.rightWide)
        case kAudioChannelLabel_LFE2: self = .name(.lfe2)
        case kAudioChannelLabel_LeftTotal: self = .name(.leftTotal)
        case kAudioChannelLabel_RightTotal: self = .name(.rightTotal)
        case kAudioChannelLabel_HearingImpaired: self = .name(.hearingImpaired)
        case kAudioChannelLabel_Narration: self = .name(.narration)
        case kAudioChannelLabel_Mono: self = .name(.mono)
        case kAudioChannelLabel_DialogCentricMix: self = .name(.dialogCentricMix)

        case kAudioChannelLabel_CenterSurroundDirect: self = .name(.centerSurroundDirect)

        case kAudioChannelLabel_Haptic: self = .haptic

            //case kAudioChannelLabel_LeftTopFront: self = .name(.leftTopFront)
            //case kAudioChannelLabel_CenterTopFront: self = .name(.centerTopFront)
            //case kAudioChannelLabel_RightTopFront: self = .name(.rightTopFront)
        case kAudioChannelLabel_LeftTopMiddle: self = .name(.leftTopMiddle)
            //case kAudioChannelLabel_CenterTopMiddle: self = .name(.centerTopMiddle)
        case kAudioChannelLabel_RightTopMiddle: self = .name(.rightTopMiddle)
        case kAudioChannelLabel_LeftTopRear: self = .name(.leftTopRear)
        case kAudioChannelLabel_CenterTopRear: self = .name(.centerTopRear)
        case kAudioChannelLabel_RightTopRear: self = .name(.rightTopRear)

        case kAudioChannelLabel_LeftSideSurround: self = .name(.leftSideSurround)
        case kAudioChannelLabel_RightSideSurround: self = .name(.rightSideSurround)
        case kAudioChannelLabel_LeftBottom: self = .name(.leftBottom)
        case kAudioChannelLabel_RightBottom: self = .name(.rightBottom)
        case kAudioChannelLabel_CenterBottom: self = .name(.centerBottom)
        case kAudioChannelLabel_LeftTopSurround: self = .name(.leftTopSurround)
        case kAudioChannelLabel_RightTopSurround: self = .name(.rightTopSurround)
        case kAudioChannelLabel_LFE3: self = .name(.lfe3)
        case kAudioChannelLabel_LeftBackSurround: self = .name(.leftBackSurround)
        case kAudioChannelLabel_RightBackSurround: self = .name(.rightBackSurround)
        case kAudioChannelLabel_LeftEdgeOfScreen: self = .name(.leftEdgeOfScreen)
        case kAudioChannelLabel_RightEdgeOfScreen: self = .name(.rightEdgeOfScreen)

        case kAudioChannelLabel_Ambisonic_W: self = .ambisonic(.w)
        case kAudioChannelLabel_Ambisonic_X: self = .ambisonic(.x)
        case kAudioChannelLabel_Ambisonic_Y: self = .ambisonic(.y)
        case kAudioChannelLabel_Ambisonic_Z: self = .ambisonic(.z)

        case kAudioChannelLabel_MS_Mid: self = .ms(.mid)
        case kAudioChannelLabel_MS_Side: self = .ms(.side)

        case kAudioChannelLabel_XY_X: self = .xy(.x)
        case kAudioChannelLabel_XY_Y: self = .xy(.y)

        case kAudioChannelLabel_BinauralLeft: self = .binaural(.left)
        case kAudioChannelLabel_BinauralRight: self = .binaural(.right)

        case kAudioChannelLabel_HeadphonesLeft: self = .headphone(.left)
        case kAudioChannelLabel_HeadphonesRight: self = .headphone(.right)
        case kAudioChannelLabel_ClickTrack: self = .clickTrack
        case kAudioChannelLabel_ForeignLanguage: self = .foreignLanguage

        case kAudioChannelLabel_Discrete: self = .discrete(.generic)

        case kAudioChannelLabel_HOA_ACN: self = .hoa(.genericACN)

        default:
            let kAudioChannelLabelTag_Discrete = kAudioChannelLabel_Discrete_0
            let kAudioChannelLabelTag_HOA_ACN = kAudioChannelLabel_HOA_ACN_0
            let kAudioChannelLabelTag_HOA_N3D = kAudioChannelLabel_HOA_N3D
            let kAudioChannelLabelTag_Object = kAudioChannelLabel_Object

            let _label = rawValue.mChannelLabel
            let _tag = _label & 0xFFFF0000
            let _index = _label & 0x0000FFFF

            switch _tag {
            case kAudioChannelLabelTag_Discrete:
                self = .discrete(.numbered(Int(_index)))
            case kAudioChannelLabelTag_HOA_ACN:
                self = .hoa(.numberedACN(Int(_index)))
            case kAudioChannelLabelTag_HOA_N3D:
                self = .hoa(.numberedN3D(Int(_index)))
            case kAudioChannelLabelTag_Object:
                self = .object(Int(_index))

            default:
                let reservedRange = kAudioChannelLabel_BeginReserved...kAudioChannelLabel_EndReserved
                if reservedRange.contains(_label) {
                    //self = .reserved(_label)
                    return nil
                } else {
                    //self = .undefined(_label)
                    return nil
                }
            }
        }
    }
}

extension AudioChannelDescription.Coordinates {
    fileprivate init(rawValue: CoreAudio.AudioChannelDescription) {
        let _flags = rawValue.mChannelFlags.rawValue
        let _coordinates = rawValue.mCoordinates

        let isMeter = (_flags & AudioChannelFlags.meters.rawValue) != 0
        //let isRectangular = (_flags & AudioChannelFlags.rectangularCoordinates.rawValue) != 0
        let isSpherical = (_flags & AudioChannelFlags.sphericalCoordinates.rawValue) != 0

        // `.rectangularCoordinates` and `.sphericalCoordinates` must be mutually exclusive.
        if isSpherical {
            //assert(!isRectangular)
            self = .spherical(.init(
                isMeter: isMeter,
                azimuth: _coordinates.0,
                elevation: _coordinates.1,
                distance: _coordinates.2
            ))
        } else {
            //assert(isRectangular)
            self = .rectangular(.init(
                isMeter: isMeter,
                leftRight: _coordinates.0,
                backFront: _coordinates.1,
                downUp: _coordinates.2
            ))
        }
    }
}
