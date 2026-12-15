export EXTENSION_NAME = AEPUserProfile
PROJECT_NAME = $(EXTENSION_NAME)
TARGET_NAME_XCFRAMEWORK = $(EXTENSION_NAME).xcframework
SCHEME_NAME_XCFRAMEWORK = $(PROJECT_NAME)

CURR_DIR := ${CURDIR}

# Tests run from the SPM test project. AEPUserProfile is the local package (../..);
# AEPCore, AEPTestUtils and AEPRulesEngine are resolved by URL.
TEST_PROJECT = TestApps/AEPUserProfileSPMTests/AEPUserProfileSPMTests.xcodeproj
TEST_DERIVED_DATA ?= build/out

# The sample app lives in one SPM project (AEPUserProfile local, AEPCore by URL).
SAMPLE_APPS_PROJECT = SampleApps/AEPUserProfileTestApp.xcodeproj
TEST_APP_IOS_SCHEME = TestApp

AEPCORE_VERSION ?= 5.13.0
DEPS_DIR = $(CURR_DIR)/.deps
DEPS_XCFRAMEWORKS = AEPCore AEPServices AEPRulesEngine
DEPS_RELEASE_URL = https://github.com/adobe/aepsdk-core-ios/releases/download/$(AEPCORE_VERSION)

SIMULATOR_ARCHIVE_PATH = $(CURR_DIR)/build/ios_simulator.xcarchive/Products/Library/Frameworks/
SIMULATOR_ARCHIVE_DSYM_PATH = $(CURR_DIR)/build/ios_simulator.xcarchive/dSYMs/
IOS_ARCHIVE_PATH = $(CURR_DIR)/build/ios.xcarchive/Products/Library/Frameworks/
IOS_ARCHIVE_DSYM_PATH = $(CURR_DIR)/build/ios.xcarchive/dSYMs/

IOS_DEVICE_NAME ?= iPhone 18 Pro
# If OS version is not specified, uses the first device name match in the list of available simulators
IOS_VERSION ?= 27.0
ifeq ($(strip $(IOS_VERSION)),)
    IOS_DESTINATION = "platform=iOS Simulator,name=$(IOS_DEVICE_NAME)"
else
    IOS_DESTINATION = "platform=iOS Simulator,name=$(IOS_DEVICE_NAME),OS=$(IOS_VERSION)"
endif

.PHONY: setup-deps archive

setup: setup-deps

# Refuse a different cached release instead of deleting a developer's dependency cache.
setup-deps:
	@set -e; \
	mkdir -p "$(DEPS_DIR)"; \
	if [ -f "$(DEPS_DIR)/.version" ]; then \
		if [ "$$(cat "$(DEPS_DIR)/.version")" != "$(AEPCORE_VERSION)" ]; then \
			echo "error: $(DEPS_DIR) contains a different Core release; use an empty dependency cache."; \
			exit 1; \
		fi; \
	else \
		for f in $(DEPS_XCFRAMEWORKS); do \
			if [ -d "$(DEPS_DIR)/$$f.xcframework" ]; then \
				echo "error: $(DEPS_DIR) contains unversioned frameworks; use an empty dependency cache."; \
				exit 1; \
			fi; \
		done; \
		printf '%s\n' "$(AEPCORE_VERSION)" > "$(DEPS_DIR)/.version"; \
	fi; \
	for f in $(DEPS_XCFRAMEWORKS); do \
		if [ -f "$(DEPS_DIR)/.$$f.ready" ] && [ -f "$(DEPS_DIR)/$$f.xcframework/Info.plist" ]; then \
			continue; \
		fi; \
		echo "Downloading $$f.xcframework $(AEPCORE_VERSION)"; \
		curl -sSfL -o "$(DEPS_DIR)/$$f.xcframework.zip" "$(DEPS_RELEASE_URL)/$$f.xcframework.zip"; \
		unzip -q -o "$(DEPS_DIR)/$$f.xcframework.zip" -d "$(DEPS_DIR)"; \
		touch "$(DEPS_DIR)/.$$f.ready"; \
	done

clean-deps:
	rm -rf "$(DEPS_DIR)"

clean:
	(rm -rf build)

open: setup-deps
	open "$(PROJECT_NAME).xcodeproj"

open-tests:
	open "$(TEST_PROJECT)"

open-app:
	open "$(SAMPLE_APPS_PROJECT)"

lint-autocorrect:
	swiftlint --fix

lint:
	swiftlint lint

check-format:
	swiftformat --lint AEPUserProfile/Sources

format:
	swiftformat .

# Verifies Package.swift ships no test code, every test file is in the SPM test project
# and the framework project builds exactly the files SwiftPM compiles.
check-test-setup:
	(sh ./Script/check-test-setup.sh)

test: unit-test-ios functional-test-ios

unit-test-ios:
	@echo "######################################################################"
	@echo "### Unit Testing iOS"
	@echo "######################################################################"
	rm -rf build/reports/iosUnitResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme AEPUserProfileTests -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosUnitResults.xcresult -enableCodeCoverage YES

# Functional tests live in the AEPUserProfileTests bundle (hostless); this lane runs only that class.
functional-test-ios:
	@echo "######################################################################"
	@echo "### Functional Testing iOS"
	@echo "######################################################################"
	rm -rf build/reports/iosFunctionalResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme AEPUserProfileTests -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosFunctionalResults.xcresult -only-testing:AEPUserProfileTests/UserProfileFunctionalTests -enableCodeCoverage YES

# Live Tags rules E2E. Not wired into CI until the published-rule prerequisite is restored.
integration-test-ios:
	@echo "######################################################################"
	@echo "### Integration (E2E) Testing iOS"
	@echo "######################################################################"
	rm -rf build/reports/iosIntegrationResults.xcresult
	xcodebuild test -project "$(TEST_PROJECT)" -scheme AEPUserProfileE2ETests -destination $(IOS_DESTINATION) -derivedDataPath "$(TEST_DERIVED_DATA)" -resultBundlePath build/reports/iosIntegrationResults.xcresult

unit-test-tvos functional-test-tvos integration-test-tvos:
	@echo "AEPUserProfile is iOS-only; there is no tvOS variant of this test category."

# SDK-only coverage: xccov omits the local static package product from its inventory,
# so export LLVM coverage straight from the instrumented test bundle instead.
coverage-lcov:
	@set -e; \
	PROFDATA=$$(find "$(TEST_DERIVED_DATA)/Build/ProfileData" -name "Coverage.profdata" | head -1); \
	BINARY="$(TEST_DERIVED_DATA)/Build/Products/Debug-iphonesimulator/AEPUserProfileTests.xctest/AEPUserProfileTests"; \
	if [ ! -f "$$PROFDATA" ] || [ ! -f "$$BINARY" ]; then echo "error: run make unit-test-ios first"; exit 1; fi; \
	mkdir -p build/coverage; \
	xcrun llvm-cov export -format=lcov "$$BINARY" -instr-profile "$$PROFDATA" "$(CURR_DIR)"/AEPUserProfile/Sources/*.swift > build/coverage/AEPUserProfile.lcov; \
	xcrun llvm-cov report "$$BINARY" -instr-profile "$$PROFDATA" "$(CURR_DIR)"/AEPUserProfile/Sources/*.swift

ci-archive: archive

archive: clean setup-deps
	xcodebuild archive -project "$(PROJECT_NAME).xcodeproj" -scheme "$(SCHEME_NAME_XCFRAMEWORK)" -configuration Release -archivePath "$(CURR_DIR)/build/ios.xcarchive" -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO
	xcodebuild archive -project "$(PROJECT_NAME).xcodeproj" -scheme "$(SCHEME_NAME_XCFRAMEWORK)" -configuration Release -archivePath "$(CURR_DIR)/build/ios_simulator.xcarchive" -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO
	xcodebuild -create-xcframework -framework "$(SIMULATOR_ARCHIVE_PATH)$(EXTENSION_NAME).framework" -debug-symbols "$(SIMULATOR_ARCHIVE_DSYM_PATH)$(EXTENSION_NAME).framework.dSYM" -framework "$(IOS_ARCHIVE_PATH)$(EXTENSION_NAME).framework" -debug-symbols "$(IOS_ARCHIVE_DSYM_PATH)$(EXTENSION_NAME).framework.dSYM" -output "$(CURR_DIR)/build/$(TARGET_NAME_XCFRAMEWORK)"

zip:
	cd build && zip -r $(EXTENSION_NAME).xcframework.zip $(EXTENSION_NAME).xcframework/
	swift package compute-checksum build/$(EXTENSION_NAME).xcframework.zip

# Builds every sample app of the sample app project.
build-app: build-sample-apps

build-sample-apps:
	@echo "######################################################################"
	@echo "### Building sample apps (SPM)"
	@echo "######################################################################"
	xcodebuild build -project "$(SAMPLE_APPS_PROJECT)" -scheme $(TEST_APP_IOS_SCHEME) -destination "generic/platform=iOS Simulator" -derivedDataPath "$(TEST_DERIVED_DATA)" CODE_SIGNING_ALLOWED=NO

test-SPM-integration:
	(sh ./Script/test-SPM.sh)

# Builds the AEPUserProfile target in Swift 6 language mode. The override variable is only
# read by that target, so the prebuilt core XCFrameworks keep their own language mode.
build-swift6: setup-deps
	xcodebuild build -project "$(PROJECT_NAME).xcodeproj" -scheme "$(PROJECT_NAME)" -destination "generic/platform=iOS Simulator" -derivedDataPath "$(TEST_DERIVED_DATA)-swift6" AEPUSERPROFILE_SWIFT_VERSION=6.0

# Compiles a Swift 6 consumer that calls the public completion handler APIs from @MainActor code.
test-swift6-consumer:
	(sh ./Script/test-swift6-consumer.sh)

# Verifies the package still builds with the minimum supported toolchain (run on Xcode 15.4 in CI).
# Uses `swift build` because `xcodebuild -scheme` opens AEPUserProfile.xcodeproj when it sits next
# to Package.swift, which can use a project format older Xcode versions cannot read.
build-min-toolchain:
	swift build --scratch-path build/min-toolchain-ios --sdk "$$(xcrun --sdk iphonesimulator --show-sdk-path)" --triple arm64-apple-ios15.0-simulator

# CocoaPods is no longer supported. These no-op targets are kept until aepsdk-commons is fixed:
# the shared workflows (ios-setup-dependencies-action, ios-release.yml) still call them.
ci-pod-install:
	@echo "CocoaPods is no longer supported; skipping pod install."

test-podspec:
	@echo "CocoaPods is no longer supported; skipping podspec verification."

version-source-code:
	(cat ./AEPUserProfile/Sources/UserProfileConstants.swift | egrep '\s*EXTENSION_VERSION\s*=\s*\"(.*)\"' | ruby -e "puts gets.scan(/\"(.*)\"/)[0] " | tr -d '"')

# make check-version VERSION=3.0.1
check-version:
	(sh ./Script/version.sh $(VERSION))
