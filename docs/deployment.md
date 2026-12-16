# Deployment

**`make deploy-preview` builds the Example app and uploads it to Firebase App
Distribution**, so a pull request can carry a link a reviewer installs on a
phone. It is the only deploy: the library itself ships by a merge into `main`
and a tag ([architecture.md](architecture.md) → *The public API*). The recipe is
the template's, in `Example/make/deploy.mk`. Push first: it refuses uncommitted
or unpushed work.

## What it builds

The `Example` scheme, Debug, signed for development with automatic signing and
the team in `Example/Support/Team.xcconfig`. `Example/Support/ExportOptions.plist`
exports it with `method = debugging`, so **only devices registered in that Apple
team can install it**. The version comes from `scripts/version.sh`, which the
project's _Write Version_ build phase runs on the built app's Info.plist, so a
build changes no tracked file.

## Where it goes

The Lightmate Development project, `lightmate-development-390f6`, to the app
*HorizontalPicker*, registered for `com.laugga.horizontal-picker-example`, and
the group `internal`; the ids are the `firebase_development_*` answers in
`.copier-answers.yml`, which `Example/make/deploy.mk` holds, and `make
deploy-info` prints them. The Example app links no Firebase SDK, so there is no
Firebase configuration file: vendoring the Google-issued one would commit a
project-wide key this public repository has no use for. Add one only if the app
starts using the SDK.

- **A registered bundle identifier never changes.** A new one is a new app
  registration. The Example app was `com.laugga.HorizontalPicker` until LM-639,
  and nothing deploys to that Firebase app any more.
- **The nickname can**: keep it the same as the Example app's display name.

## What it needs

Once per machine, none of it committed:

- Xcode signed in with an account on the Apple team `JJC3QT2D2L`; a tester's
  device is registered in that team by hand before it can install a build.
- The `firebase` CLI with access to the project, by its own login or, on the ops
  host, a service account's key. The upload is billed to the project it goes to
  (`GOOGLE_CLOUD_QUOTA_PROJECT`, set by the recipe). Without that, a service
  account's call is billed to its own project and fails with a 403 that names
  that project; enabling the API there is the wrong fix (LM-698).
- The group `internal`, which `make deploy-preview` never creates.

It prints a tester install link, which goes in the pull request's `## Try it`
section, replaced on the next build rather than appended.
