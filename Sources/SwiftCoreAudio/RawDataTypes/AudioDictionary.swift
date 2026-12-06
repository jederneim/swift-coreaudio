// SPDX-License-Identifier: BSL-1.0

// Distributed under the Boost Software License, Version 1.0.
//    (See accompanying file LICENSE_1_0.txt or copy at
//          https://www.boost.org/LICENSE_1_0.txt)

import Foundation

// Each framework uses its own dictionary scheme.
// This one is for CoreAudio.

struct AudioDictionary {
    private(set) var dictionary: [String: Any]

    init() {
        self.dictionary = [:]
    }

    init(dictionary: [String: Any]) {
        self.dictionary = dictionary
    }
}

extension AudioDictionary {
    /* sealed */ protocol Storable {}

    protocol Compatible {
        associatedtype DictionaryValue: Storable
        var audioDictionaryValue: DictionaryValue { get }
        init(audioDictionaryValue: DictionaryValue)
    }

    protocol Convertible {
        var audioDictionary: [String: Any] { get }
        init(audioDictionary: [String: Any])
    }
}

extension String: AudioDictionary.Storable {}
extension Int: AudioDictionary.Storable {}
extension Array: AudioDictionary.Storable where Element == Dictionary<String, Any>{}

extension Bool: AudioDictionary.Compatible {
    var audioDictionaryValue: Int {
        self ? 1 : 0
    }

    init(audioDictionaryValue: Int) {
        self = audioDictionaryValue != 0
    }
}

extension AudioDictionary {
    subscript<Value>(key: String) -> Value?
    where Value: Storable {
        get {
            dictionary[key] as? Value
        }
        set {
            if let newValue {
                dictionary[key] = newValue
            } else {
                dictionary.removeValue(forKey: key)
            }
        }
    }

    subscript<Value>(key: String) -> Value?
    where Value: Compatible {
        get {
            (self[key] as Value.DictionaryValue?).map {
                .init(audioDictionaryValue: $0)
            }
        }
        set {
            self[key] = newValue.map {
                $0.audioDictionaryValue
            }
        }
    }

    subscript<Value>(key: String) -> [Value]?
    where Value: Convertible {
        get {
            (self[key] as [[String: Any]]?).map { $0.map {
                .init(audioDictionary: $0)
            } }
        }
        set {
            self[key] = newValue.map { $0.map {
                $0.audioDictionary
            } }
        }
    }
}
