# HorizontalPicker

`LAUPickerView` is a horizontal *spinning-wheel* picker view for iOS.

It is the same idea as `UIPickerView`, but the wheel runs left to right: a
component is a row of **columns** instead of a column of rows. It follows
`UIPickerView`'s data source and delegate semantics, so if you have written one
you have written the other.

![HorizontalPicker example](docs/figures/overview_example_screenshot.png "The Native Comparison scenario: LAUPickerView above, UIPickerView below, over the same values")

## What it does

- One or more components, each a row of columns that spins and snaps to the
  selected one, with a click and a haptic as it passes each column
- Titles from the delegate, or a view of your own for each column
- The selection on the left, in the centre or on the right
- Components shown and hidden, animated, and data reloaded at any time
- An Example app with a scenario for each of these, and one comparing the
  picker with `UIPickerView`

## Requirements

* iOS 17.0 or later
* iPhone and iPad
* Swift 5.9 or later

## Installation

Add the package to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/laugga/horizontal-picker-ios.git", from: "0.4.1")
]
```

and the library to your target, naming the package by its repository:

```swift
.product(name: "HorizontalPicker", package: "horizontal-picker-ios")
```

Or in Xcode, *File > Add Package Dependencies…* and enter the repository URL.
Then `import HorizontalPicker`, and follow [`docs/usage.md`](docs/usage.md):
add the picker, implement its data source and delegate, and drive it.

## Working on it

Run `make` to see every command, `make check test` before each push, and
`make run` to launch the Example app on a simulator.
[`AGENTS.md`](AGENTS.md) is how to work in this repository, and
[`docs/`](docs) how it is built and released.

## License

MIT. See [LICENSE](LICENSE).
