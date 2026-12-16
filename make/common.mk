# From laugga/ops-templates: change it there.
LOGS        := build/logs
RESULTS     := build/results
STEP_ERRORS := error:|failed
VERSION_SH  := scripts/version.sh

SCHEME ?= HorizontalPicker
# Hidden, as SwiftPM's own is, so the coverage leaves out a dependency's checkout.
DERIVED := .build/DerivedData
XCODE    = xcodebuild -quiet -scheme $(SCHEME) -derivedDataPath $(DERIVED) CODE_SIGNING_ALLOWED=NO

.DEFAULT_GOAL := help
.PHONY: help check build test lint lint-fix lint-baseline-update run clean logs deploy-preview deploy-info coverage-floor-update

LOGS_THEN = $(MAKE) --no-print-directory -s -C Example logs STEP=$(STEP)

help:
	@awk 'BEGIN {FS = ":.*?## "} /^##@ / {printf "\n%s\n", substr($$0, 5)} \
		/^[a-zA-Z_-]+:.*?## / {printf "  make %-23s %s\n", $$1, $$2}' \
		$(wordlist 2,99,$(MAKEFILE_LIST)) $(firstword $(MAKEFILE_LIST))

step = mkdir -p $(LOGS); $(2) > $(LOGS)/$(1).log 2>&1 || { \
	{ grep -E '$(STEP_ERRORS)' $(LOGS)/$(1).log || tail -n 20 $(LOGS)/$(1).log; } | head -30; \
	echo "$(1): FAILED, full log in $(LOGS)/$(1).log"; exit 1; }


script = swift scripts/$(1).swift
DEVICE    = $${TEST_DEVICE:-$$(xcrun simctl list devices available | grep -oE 'iPhone [0-9]+[^(]*' | tail -1 | xargs)}
SIMULATOR = $${TEST_DEST:-platform=iOS Simulator,name=$(DEVICE)}

tests = rm -rf "$(RESULTS)/$(1).xcresult"; mkdir -p $(LOGS) $(RESULTS); \
	$(XCODE) test -destination "$(SIMULATOR)" $(2) -resultBundlePath $(RESULTS)/$(1).xcresult \
		> $(LOGS)/$(1).log 2>&1; status=$$?; \
	xcrun xcresulttool get test-results summary --path $(RESULTS)/$(1).xcresult --compact \
		> $(RESULTS)/$(1)-summary.json 2>/dev/null; \
	$(call script,test-summary) $(1) $(RESULTS)/$(1)-summary.json || grep -E 'error:' $(LOGS)/$(1).log | head -30; \
	[ $$status -eq 0 ] || { echo "$(1): FAILED, full log in $(LOGS)/$(1).log"; exit 1; }


##@ Before each push

check: lint test ## Everything a push must pass

##@ Build and test

build: ## Compile the package for the simulator
	@$(call step,build,$(XCODE) build -destination 'generic/platform=iOS Simulator')
	@echo "build: ok"

test: ## Run the package's tests on the newest iPhone simulator (TEST_DEVICE= picks one), with line coverage held to .coverage-floor
	@$(call tests,test,-enableCodeCoverage YES)
	@xcrun xccov view --report --json $(RESULTS)/test.xcresult > $(RESULTS)/coverage.json
	@$(call script,coverage) check $(RESULTS)/coverage.json

coverage-floor-update: test ## Raise .coverage-floor to today's line coverage
	@$(call script,coverage) floor-update $(RESULTS)/coverage.json

SWIFTLINT := swiftlint lint --quiet --config .swiftlint.yml
# Not --recursive, which reads the rules' fixtures and the build folders too.
swift-files = find $(wildcard Sources Tests Example) -name '*.swift' \
	! -path 'Tests/Lint/*' ! -path '*/.build/*' ! -path '*/build/*' -print0
swift-format = $(swift-files) | xargs -0 swift format


lint: ## SwiftLint, swift-format, the docs and the baseline; reads only
	@[ -f .swiftlint.yml ] || { echo "lint: no .swiftlint.yml — the library's SwiftLint configuration is missing"; exit 1; }
	@[ -f .swiftlint-baseline.json ] || { echo "lint: no .swiftlint-baseline.json — one with no findings is []"; exit 1; }
	@$(call step,lint-swiftlint,$(SWIFTLINT) --strict --baseline .swiftlint-baseline.json)
	@$(call step,lint-format,$(swift-format) lint --strict)
	@$(call step,lint-docs,$(call script,docs) check $(MAKEFILE_LIST))
	@$(call step,lint-baselines,$(call script,baselines) check .swiftlint-baseline.json \
		-- .swiftlint.yml .swiftlint.practice.yml make/common.mk)
	@echo "lint: ok"

lint-fix: ## Apply every automatic fix: swift-format, then SwiftLint's
	$(swift-format) --in-place
	swiftlint --fix --quiet --config .swiftlint.yml

lint-baseline-update: ## Freeze today's SwiftLint findings into the baseline, for a new rule
	$(SWIFTLINT) --write-baseline .swiftlint-baseline.json || true
	plutil -convert json -r -o .swiftlint-baseline.json .swiftlint-baseline.json


clean: ## Remove build products
	rm -rf .build build
	$(MAKE) -C Example clean

##@ Example app

run: ## Build and launch the Example app on the newest iPhone simulator (TEST_DEVICE= picks one)
	@$(MAKE) --no-print-directory -C Example run

LOGS_THEN ?=

logs: ## Print the end of each step's log, or one: make logs STEP=<step>
	@for f in $(if $(STEP),$(LOGS)/$(STEP).log,$(LOGS)/*.log); do \
		[ -f "$$f" ] || continue; echo "== $$f"; tail -n 200 "$$f"; done
	@$(LOGS_THEN)

.PHONY: logs


deploy-preview: ## Build and upload the Example app to Firebase App Distribution
	@$(MAKE) --no-print-directory -C Example deploy-preview

deploy-info: ## Print what deploy-preview uploads, and where, as NAME=value lines
	@$(MAKE) --no-print-directory -s -C Example deploy-info

##@ Version

export VERSION_TASK_PREFIXES

version: ## Print LANE, VERSION, BUILD_NUMBER, FULL_VERSION and COMMIT
	@$(VERSION_SH)

check-deployable: ## Refuse unless every change is committed and pushed
	@$(VERSION_SH) check-deployable

check-release: ## Refuse unless HEAD is a final X.Y.Z tag on dev or a release/X.Y.Z branch
	@$(VERSION_SH) check-release

.PHONY: version check-deployable check-release

