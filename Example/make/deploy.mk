# From laugga/ops-templates: change it there.
COMMIT := $(shell git rev-parse --short HEAD 2>/dev/null)

lane-must-be = lane=$$($(VERSION_SH) lane) || exit 1; [ "$$lane" = $(1) ] || { \
	echo "$@: deploys a $(1) build, and HEAD is a $$lane build" >&2; exit 1; }

# In CI the credential is already in the environment, so a deploy refuses to build
# with it. $(1) is the goal that must be built, $(2) the command that builds it.
ci-needs-built = [ -z "$(CI)" ] || $(MAKE) -q $(1) || { \
	echo "$@: no build of $(COMMIT) yet: run $(2) before signing in" >&2; exit 1; }

FIREBASE_PROJECT := lightmate-development-390f6
FIREBASE_APP     := 1:480717957783:ios:a18bd24238a41a038f97d2
FIREBASE_GROUPS  := internal

##@ Ship

ARCHIVE_PATH   ?= build/$(SCHEME).xcarchive
EXPORT_PATH    ?= build/export
EXPORT_OPTIONS ?= Support/ExportOptions.plist

APP_INFO      = $(ARCHIVE_PATH)/Products/Applications/$(APP_NAME).app/Info.plist
IPA           = $(EXPORT_PATH)/$(APP_NAME).ipa
RELEASE_NOTES := build/release-notes.txt

ARCHIVED := $(EXPORT_PATH)/.archived-$(COMMIT)

# Debug, not Release: the development identity, which installs next to the App Store app.
# An archive of a dirty tree is not the commit's, so it leaves no file and is made again.
$(ARCHIVED):
	@rm -rf "$(ARCHIVE_PATH)" "$(EXPORT_PATH)"
	@$(call step,archive,xcodebuild archive -project "$(PROJECT)" -scheme "$(SCHEME)" \
		-configuration Debug -destination 'generic/platform=iOS' \
		-archivePath "$(ARCHIVE_PATH)" -allowProvisioningUpdates)
	@$(call step,export,xcodebuild -exportArchive -archivePath "$(ARCHIVE_PATH)" \
		-exportPath "$(EXPORT_PATH)" -exportOptionsPlist "$(EXPORT_OPTIONS)" -allowProvisioningUpdates)
	@case "$$($(VERSION_SH) full-version)" in *-dirty) ;; *) touch $@ ;; esac
	@echo "archive: ok"

archive: $(ARCHIVED)

firebase-ready = case "$(FIREBASE_PROJECT)$(FIREBASE_APP)" in *REPLACE-ME*) \
		echo "Firebase is still the placeholder: answer firebase_development_project and" >&2; \
		echo "firebase_development_app with copier update first." >&2; exit 1 ;; esac; \
	[ -n "$(FIREBASE_PROJECT)" ] && [ -n "$(FIREBASE_APP)" ] || { \
		echo "Firebase project or app is empty: answer firebase_development_project and" >&2; \
		echo "firebase_development_app with copier update first." >&2; exit 1; }

# The workflow's service account may not bill the project, so CI leaves it out.
distribute = git log -1 \
	--format="$$(git rev-parse --abbrev-ref HEAD) @ %h · Build $$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$(APP_INFO)")%n%n%s" \
	> "$(RELEASE_NOTES)" && \
	$(if $(CI),,GOOGLE_CLOUD_QUOTA_PROJECT="$(FIREBASE_PROJECT)") firebase appdistribution:distribute "$(IPA)" --project "$(FIREBASE_PROJECT)" \
		--app "$(FIREBASE_APP)" --groups "$(FIREBASE_GROUPS)" --release-notes-file "$(RELEASE_NOTES)"

deploy-preview: check-deployable ## Upload this branch's build to the internal group, for a pull request
	@$(firebase-ready)
	@$(MAKE) --no-print-directory archive
	@$(distribute)
	@echo "deploy-preview: ok"

.PHONY: archive deploy-preview


.PHONY: deploy-info

deploy-info: ## Print what deploy-preview uploads, and where, as NAME=value lines
	$(info DEPLOYS_TO=app-distribution)
	$(info CI_DEPLOYS=)
	$(info FIREBASE_DEVELOPMENT_PROJECT=$(FIREBASE_PROJECT))
	$(info FIREBASE_DEVELOPMENT_APP=$(FIREBASE_APP))
	$(info FIREBASE_GROUPS=$(FIREBASE_GROUPS))
	$(info FIREBASE_CONFIG=)
	$(info FIREBASE_APP_PLATFORM=ios)
	$(info APP_IDENTIFIER=com.laugga.horizontal-picker-example)
	$(info APP_NAME=HorizontalPicker)
	@:
