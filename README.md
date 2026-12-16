# Horizontal Picker

`LAUPickerView` is a horizontal *spinning-wheel* picker view for iOS apps:
`UIPickerView` on its side, a component a row of **columns** instead of a
column of rows, with the same data source and delegate semantics.

![HorizontalPicker example](docs/figures/overview_example_screenshot.png "The Native Comparison scenario: LAUPickerView above, UIPickerView below, over the same values")

## What it does

- One or more components, each a row of columns that spins and snaps to the
  selected one, with a click and a haptic as it passes each column
- Titles from the delegate, or a view of your own for each column, with the
  selection on the left, in the centre or on the right
- Components shown and hidden, animated, and data reloaded at any time
- An Example app with a scenario for each of these, and one comparing the
  picker with `UIPickerView`
- Runs on iPhone and iPad (*Requirements*, below)

### Requirements

* iOS 17.0 or later
* iPhone and iPad
* Swift 5.9 or later

## Getting started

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

To work on it, run `make` to see every command, and `make run` to
launch the Example app on a simulator.

## Learn more

- [`docs/usage.md`](docs/usage.md): how an app uses the picker
- [`AGENTS.md`](AGENTS.md): how to work in this repository, for people and agents
- [`docs/`](docs): how it is built and released
- [`LICENSE`](LICENSE): MIT
