# Draftable

![Swift](https://img.shields.io/badge/Swift-6.0-orange.svg)
![Platforms](https://img.shields.io/badge/Platforms-iOS%20%7C%20macOS%20%7C%20tvOS%20%7C%20watchOS%20%7C%20visionOS-blue.svg)
[![SwiftPM](https://img.shields.io/badge/SwiftPM-compatible-brightgreen.svg)](https://swift.org/package-manager/)

A Swift macro that generates a mutable, all-optional `Draft` companion for a value type. Fill it in incrementally, then call `validated()` to get the complete value back once every required field is set.

## Usage

```swift
import Draftable

@Draftable
struct User: Equatable {
    var id: Int
    var name: String
    var email: String?
    var roles: [String] = []
}

var draft = User.Draft()
draft.name = "Ada"
draft.validated()   // nil, id is still missing

draft.id = 42
draft.validated()   // User(id: 42, name: "Ada", email: nil, roles: [])
```

`@Draftable` adds a nested `Draft` where required (non-optional, no default) properties become optional, while optional and defaulted properties are carried through unchanged. `validated()` returns `nil` until every required field is present, then rebuilds the value through its memberwise initializer. It applies to structs only.

## Installation

```swift
dependencies: [
    .package(url: "https://github.com/ramikay/swift-draftable-macro.git", from: "1.0.0"),
]
```

Then add the `Draftable` product to your target's dependencies:

```swift
.target(
    name: "MyTarget",
    dependencies: [
        .product(name: "Draftable", package: "swift-draftable-macro"),
    ]
),
```

## Requirements

Swift 6.0+ (Xcode 16+).
