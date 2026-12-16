PROJECT  := HorizontalPickerExample.xcodeproj
SCHEME   := Example
APP_NAME := HorizontalPickerExample

NOSIGN  := CODE_SIGNING_ALLOWED=NO
# Hidden from the root's lint, which reads Example/: a dependency's checkout is in here.
DERIVED := .build/DerivedData
APP     := $(DERIVED)/Build/Products/Debug-iphonesimulator/$(APP_NAME).app
XCODE   := xcodebuild -quiet -project $(PROJECT) -scheme $(SCHEME) -derivedDataPath $(DERIVED) $(NOSIGN)

LOGS        := build/logs
STEP_ERRORS := error:|failed

.DEFAULT_GOAL := help
.PHONY: help build test run clean

help:
	@awk 'BEGIN {FS = ":.*?## "} /^##@ / {printf "\n%s\n", substr($$0, 5)} \
		/^[a-zA-Z_-]+:.*?## / {printf "  make %-23s %s\n", $$1, $$2}' \
		$(wordlist 2,99,$(MAKEFILE_LIST)) $(firstword $(MAKEFILE_LIST))

step = mkdir -p $(LOGS); $(2) > $(LOGS)/$(1).log 2>&1 || { \
	{ grep -E '$(STEP_ERRORS)' $(LOGS)/$(1).log || tail -n 20 $(LOGS)/$(1).log; } | head -30; \
	echo "$(1): FAILED, full log in $(LOGS)/$(1).log"; exit 1; }

VERSION_SH := ../scripts/version.sh

##@ Version

export VERSION_TASK_PREFIXES

version: ## Print LANE, VERSION, BUILD_NUMBER, FULL_VERSION and COMMIT
	@$(VERSION_SH)

check-deployable: ## Refuse unless every change is committed and pushed
	@$(VERSION_SH) check-deployable

check-release: ## Refuse unless HEAD is a final X.Y.Z tag on dev or a release/X.Y.Z branch
	@$(VERSION_SH) check-release

.PHONY: version check-deployable check-release

include make/deploy.mk

##@ Build and test

BUILD_DEST := generic/platform=iOS Simulator

build: ## Compile the Example app for the simulator
	xcodebuild build -project $(PROJECT) -scheme $(SCHEME) \
		-destination '$(BUILD_DEST)' $(NOSIGN)

test: ## Say where the tests actually are
	@echo "the package's tests run at the repository root: make test"
	@echo "this scheme builds the Example app; it has no tests of its own yet"

DEVICE    = $${TEST_DEVICE:-$$(xcrun simctl list devices available | grep -oE 'iPhone [0-9]+[^(]*' | tail -1 | xargs)}
SIMULATOR = $${TEST_DEST:-platform=iOS Simulator,name=$(DEVICE)}


run: ## Build, install and launch on the newest iPhone simulator (TEST_DEVICE= picks one)
	@$(call step,run,$(XCODE) build -destination "$(SIMULATOR)")
	@device="$(DEVICE)"; xcrun simctl boot "$$device" 2>/dev/null; \
		xcrun simctl install "$$device" "$(APP)" && \
		xcrun simctl launch "$$device" "$$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$(APP)/Info.plist")" \
			> /dev/null && echo "run: launched on $$device"


clean: ## Remove build products
	xcodebuild clean -project $(PROJECT) -scheme $(SCHEME) || true
	rm -rf .build build

LOGS_THEN ?=

logs: ## Print the end of each step's log, or one: make logs STEP=<step>
	@for f in $(if $(STEP),$(LOGS)/$(STEP).log,$(LOGS)/*.log); do \
		[ -f "$$f" ] || continue; echo "== $$f"; tail -n 200 "$$f"; done
	@$(LOGS_THEN)

.PHONY: logs

