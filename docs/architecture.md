# Architecture

How Horizontal Picker is put together. Keep it to what a newcomer needs before
changing it: the parts, which may use which, and the patterns used, each named.

## The parts

A Swift package with one library, and an iOS app that shows it working.

| Part | Is | May use |
|---|---|---|
| `Sources/HorizontalPicker/` | the library | UIKit, Foundation, AudioToolbox |
| `Tests/HorizontalPickerTests/` | its tests, with XCTest | the library |
| `Example/` | the Example app, one scenario a screen | the library, UIKit |

**`LAUPickerView` is a horizontal *spinning-wheel* picker**: the same idea as
`UIPickerView`, with columns running left to right instead of rows running top
to bottom, and the same data source and delegate semantics. Pure Swift and
UIKit, with no dependencies and no `@objc` anywhere in its interface.

| Type | What it is | Public |
|---|---|---|
| `LAUPickerView` | The picker | API |
| `LAUPickerViewDataSource`, `LAUPickerViewDelegate` | What a consumer adopts | API |
| `LAUPickerSelectionAlignment` | Where the selection sits: left, center or right | API |
| `LAUPickerTableView`, its `LAUPickerTableViewDataSource` and `LAUPickerTableViewDelegate` | One component, a row of columns | for composition only |
| `LAUPickerViewLabel`, `LAUPickerTableInputSound` | A column's title, and the click-input sound | for composition only |
| `LAUPickerColumnLayout`, `LAUPickerColumnCell`, `LAUPickerTouchGestureRecognizer` | The layout, cell and touch handling of a component | internal |

`Sources/HorizontalPicker/Resources/tick.caf` is the click-input sound, loaded
through `Bundle.module`.

## The public API

**A consumer may track `main` rather than a version tag**, so a change to the
public API reaches an app with no version gate in between: say so in the pull
request. Lightmate is the one known consumer.

- **Build against `LAUPickerView` and its two protocols.** The types marked *for
  composition only* above are public for the picker's own composition, not as
  API, and `xcodebuild` lets you reach them from outside the module all the same.
- **The protocols are plain Swift protocols**, so an adopting type does not have
  to be an `NSObject` subclass.
- **Every delegate method has a default implementation** in a protocol
  extension, not an `@objc optional` requirement. A new delegate method without
  one is a source-breaking change for every consumer.
- **The repository is `horizontal-picker-ios`; the package, product and module
  are `HorizontalPicker`.** The repository was `HorizontalPicker` until LM-639,
  and only its URL changed: a consumer depends on
  `https://github.com/laugga/horizontal-picker-ios.git` and names the product as
  `.product(name: "HorizontalPicker", package: "horizontal-picker-ios")`.
- **The GitHub Releases are the changelog.** There is no changelog file: a
  Release's notes are generated from its pull requests, so a pull request's title
  is what a consumer reads. `0.3.0` is before the Swift rewrite; `0.4.0` is the
  first tag with it. Tags are cut with `/cut-release`, never by hand.

## Conventions

- **Type names carry the `LAUPicker` prefix; the module is `HorizontalPicker`.**
  Consumers write `import HorizontalPicker` and then use `LAUPickerView`. A new
  type takes the prefix too.
- **Every file in `Sources/` opens with the MIT-style license header block**
  carrying its file name and `HorizontalPicker`; copy it into a new file.
  `Tests/` and `Example/` use the short four-line Xcode header instead.
- **Public API is documented with `///` doc comments**: the protocols say what
  each method returns, and what the default does.
- **A new resource is declared in `Package.swift`'s `resources`**, as
  `tick.caf` is, or it is silently absent at runtime.

## The Example app

`Example/HorizontalPickerExample.xcodeproj` builds the Example app only. It
depends on the repository root as a *local* Swift package, so it builds the
sources in the working tree through the same `Package.swift`.

**The app is `HorizontalPickerExample` in every name but its display name,
*HorizontalPicker***, as ops-templates' names give *A library's Example app*:
the target, product, module, project and source directory are
`HorizontalPickerExample`; the scheme is `Example`, as in every library; and
`CFBundleDisplayName` in `Example/Support/HorizontalPickerExample-Info.plist`
is what the home screen shows and what the Firebase app is nicknamed.

**It is a catalog**: thirteen scenarios in six sections, each a
`ScenarioViewController` subclass under
`Example/HorizontalPickerExample/Scenarios/<Section>/` that builds its picker
through the public API alone, and an entry in `Catalog.swift`.

**It is kept in step with the library, always**: a change is not finished until
the Example reflects it.

- **New public API** gets a scenario, or joins one that already fits.
- **Changed public API**: every call site in `Example/` changes with it, in the
  same pull request.
- **Removed public API**: the scenarios that used it go with it.
- **A fixed bug** gets a scenario under `Scenarios/Regressions/` that shows the
  behaviour it fixed.
- **A change to how it looks** retakes `docs/figures/overview_example_screenshot.png`,
  which the README shows.
