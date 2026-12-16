# AGENTS.md

A map of this repository for agents and contributors; the detail is in the
files it points to. Workflow conventions — branches, pull requests, task
references, the version scheme — live in
[laugga/ops](https://github.com/laugga/ops).

## Commands

`make help` lists every target, and the make guide in
[laugga/ops-templates](https://github.com/laugga/ops-templates/blob/main/docs/make.md) says what each means. **Run `make check test` before each push**; CI runs
it on every pull request into `dev` and `main`, as one job, `Build and test`, the check *Require CI* requires. Each step prints one line, and a
step that fails prints its errors and the path of its log in `build/logs/`.
`TEST_DEVICE='iPhone Air' make test` picks the simulator; the default is the
newest numbered iPhone installed. `swift build` and `swift test` fail with
`no such module 'UIKit'`: they build for macOS, so everything goes through
`xcodebuild` and an iOS Simulator.

## Where it came from

Made before the template, and brought under
[laugga/ops-templates](https://github.com/laugga/ops-templates) as the kind
`library-swift`, with every name an answer from the repository's row.
`.copier-answers.yml` is Copier's: edit it only through Copier. The template's
files are never edited here, and one that differs from its kind's is reported
as a warning: a change every repository of this kind should get is a pull
request to ops-templates and arrives with `copier update`, and one only this
repository needs goes in its own files.

## This repository

`horizontal-picker-ios` is Horizontal Picker, a public Swift package with the
module `HorizontalPicker`, whose picker is `LAUPickerView`, and its Example app,
`HorizontalPickerExample`, which a reviewer installs to see the library on a
device. Every name is the row's
([ops-templates' names](https://github.com/laugga/ops-templates/blob/main/docs/names.md)), and every bundle identifier is under
`com.laugga.horizontal-picker`: the Example app's is
`com.laugga.horizontal-picker-example`, and its display name is *HorizontalPicker*.

**A consumer may track `main` rather than a tag**, so a change to the public
API reaches an app with no version gate: say so in the pull request.
[`docs/architecture.md`](docs/architecture.md) → *The public API*.

## Layout

| Path | What it is |
|---|---|
| `Package.swift` | The package, iOS 17 only, with `tick.caf` its one resource |
| `Sources/HorizontalPicker/`, `Tests/HorizontalPickerTests/` | The library, and its tests, which run at the root: the Example scheme has no testables |
| `Example/` | The Example app, its scheme `Example`; it has its own `Makefile`, and the root's `deploy-preview` delegates to it. Its _Write Version_ build phase alone sets its version |
| `Example/HorizontalPickerExample/Catalog/`, `Example/HorizontalPickerExample/Scenarios/` | The index a reviewer opens, and one view controller per scenario; `Catalog.swift` lists them |
| `Example/HorizontalPickerExample/Resources/` | What ships in the Example app: `Assets.xcassets`, and `PrivacyInfo.xcprivacy`, which declares each required-reason API the app and `HorizontalPicker` use (none today) |
| `Example/Support/` | What only the build reads: `HorizontalPickerExample-Info.plist`, the Example app's Info.plist, which the build never generates; `Team.xcconfig`, the Apple team; and the export options |
| `docs/` | [The library's design, conventions and traps](docs/architecture.md), [how a consumer uses it](docs/usage.md), [the try-it build](docs/deployment.md), and `docs/figures/`, the README's screenshots |
| `make/`, `scripts/` | The targets, and the scripts they run, from ops-templates: never edit; `Makefile` includes `make/` and adds this repository's own |
| `CLAUDE.md` | The one line that loads this file into every Claude Code session; from ops-templates: never edit |
| `.swiftlint.yml` | The lint configuration; a rule of this repository's own goes under `custom_rules`, with a message that says what it holds and why |
| `.swiftlint-baseline.json` | The findings the library and its tests came with, written by `make lint-baseline-update`; it only shrinks. A length finding is frozen by its exact count, so one line more or less there fails `make lint` again: split the file, or write the baseline again |
| `.coverage-floor` | The line coverage `make test` holds; `make coverage-floor-update` raises it |
| `.github/workflows/` | `ci.yml`, the gate |

## The gate

**The gate is a Mac, as `Sources/` imports UIKit**: `ci.yml`, with
`make build` and `make test` running `xcodebuild` on an iOS Simulator. It covers
the package, not the Example app: run `make -C Example build` when you change
that.

**A change to the library changes its scenario and its tests with it**:
[`docs/architecture.md`](docs/architecture.md) → *The Example app*.
