// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

public struct AudioChannelLayout {
    // `nil` means the channel has no valid description.
    let descriptions: [AudioChannelDescription?]
}

public enum AudioChannelDescription: Sendable, Equatable, Hashable {
    public enum Coordinates: Sendable, Hashable {
        public struct Rectangular: Sendable, Equatable, Hashable {
            var isMeter: Bool

            var leftRight: Float
            var backFront: Float
            var downUp: Float
        }

        public struct Spherical: Sendable, Equatable, Hashable {
            var isMeter: Bool

            var azimuth: Float
            var elevation: Float
            var distance: Float
        }

        case rectangular(Rectangular)
        case spherical(Spherical)
    }

    public enum Name: Sendable, Equatable, Hashable {
        case left
        case right
        case center
        case lfeScreen
        case leftSurround
        case rightSurround
        case leftCenter
        case rightCenter
        case centerSurround
        case leftSurroundDirect
        case rightSurroundDirect
        case topCenterSurround
        case verticalHeightLeft
        case verticalHeightCenter
        case verticalHeightRight

        case topBackLeft
        case topBackCenter
        case topBackRight

        case rearSurroundLeft
        case rearSurroundRight
        case leftWide
        case rightWide
        case lfe2
        case leftTotal
        case rightTotal
        case hearingImpaired
        case narration
        case mono
        case dialogCentricMix

        case centerSurroundDirect

        public static var leftTopFront: Self { .verticalHeightLeft }
        public static var centerTopFront: Self { .verticalHeightCenter }
        public static var rightTopFront: Self { .verticalHeightRight }
        case leftTopMiddle
        public static var centerTopMiddle: Self { .topCenterSurround }
        case rightTopMiddle
        case leftTopRear
        case centerTopRear
        case rightTopRear

        case leftSideSurround
        case rightSideSurround
        case leftBottom
        case rightBottom
        case centerBottom
        case leftTopSurround
        case rightTopSurround
        case lfe3
        case leftBackSurround
        case rightBackSurround
        case leftEdgeOfScreen
        case rightEdgeOfScreen
    }

    // First-order Ambisonics
    public enum Ambisonic: Sendable, Equatable, Hashable {
        case w
        case x
        case y
        case z
    }

    // Mid/Side recording
    public enum MS: Sendable, Equatable, Hashable {
        case mid
        case side
    }

    // X-Y recording
    public enum XY: Sendable, Equatable, Hashable {
        case x
        case y
    }

    // Binaural recording
    public enum Binaural: Sendable, Equatable, Hashable {
        case left
        case right
    }

    public enum Headphone: Sendable, Equatable, Hashable {
        case left
        case right
    }

    public enum Discrete: Sendable, Equatable, Hashable {
        case generic
        case numbered(Int)
    }

    public enum HOA: Sendable, Equatable, Hashable {
        case genericACN
        case numberedACN(Int)
        // case numberedSN3D(Int) // FIXME: How can this be distinguished from `numberedACN`?
        case numberedN3D(Int)
    }

    case unknown
    case unused
    case coordinates(Coordinates)

    case name(Name)
    case haptic
    case ambisonic(Ambisonic)
    case ms(MS)
    case xy(XY)
    case binaural(Binaural)
    case headphone(Headphone)
    case clickTrack
    case foreignLanguage

    case discrete(Discrete)
    case hoa(HOA)
    case object(Int)

    //case reserved(AudioChannelLabel)
    //case undefined(AudioChannelLabel)
}
