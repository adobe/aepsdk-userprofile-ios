export EXTENSION_NAME = AEPUserProfile
PROJECT_NAME = $(EXTENSION_NAME)
TARGET_NAME_XCFRAMEWORK = $(EXTENSION_NAME).xcframework
SCHEME_NAME_XCFRAMEWORK = $(PROJECT_NAME)

CURR_DIR := ${CURDIR}

AEPCORE_VERSION ?= 5.13.0
DEPS_DIR = $(CURR_DIR)/.deps
DEPS_XCFRAMEWORKS = AEPCore AEPServices AEPRulesEngine
DEPS_RELEASE_URL = https://github.com/adobe/aepsdk-core-ios/releases/download/$(AEPCORE_VERSION)

SIMULATOR_ARCHIVE_PATH = $(CURR_DIR)/build/ios_simulator.xcarchive/Products/Library/Frameworks/
SIMULATOR_ARCHIVE_DSYM_PATH = $(CURR_DIR)/build/ios_simulator.xcarchive/dSYMs/
IOS_ARCHIVE_PATH = $(CURR_DIR)/build/ios.xcarchive/Products/Library/Frameworks/
IOS_ARCHIVE_DSYM_PATH = $(CURR_DIR)/build/ios.xcarchive/dSYMs/

lint-autocorrect:
	./Pods/SwiftLint/swiftlint --fix

lint:
	./Pods/SwiftLint/swiftlint lint

check-format:
	swiftformat --lint AEPUserProfile/Sources
	
format:
	swiftformat .

generate-lcov:
	xcrun llvm-cov export -format="lcov" .build/debug/AEPRulesEnginePackageTests.xctest/Contents/MacOS/AEPRulesEnginePackageTests -instr-profile .build/debug/codecov/default.profdata > info.lcov

pod-install:
	(pod install --repo-update)

pod-repo-update:
	(pod repo update)

pod-update: pod-repo-update
	(pod update)

.PHONY: setup-deps archive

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

open: setup-deps
	open "$(PROJECT_NAME).xcodeproj"

clean:
	(rm -rf build)

test: clean
	@echo "######################################################################"
	@echo "### Testing iOS"
	@echo "######################################################################"
	xcodebuild test -workspace $(PROJECT_NAME).xcworkspace -scheme $(PROJECT_NAME)Tests -destination 'platform=iOS Simulator,name=iPhone 18 Pro,OS=27.0' -derivedDataPath build/out -enableCodeCoverage YES

archive: clean setup-deps
	xcodebuild archive -project "$(PROJECT_NAME).xcodeproj" -scheme "$(SCHEME_NAME_XCFRAMEWORK)" -configuration Release -archivePath "$(CURR_DIR)/build/ios.xcarchive" -destination "generic/platform=iOS" CODE_SIGNING_ALLOWED=NO
	xcodebuild archive -project "$(PROJECT_NAME).xcodeproj" -scheme "$(SCHEME_NAME_XCFRAMEWORK)" -configuration Release -archivePath "$(CURR_DIR)/build/ios_simulator.xcarchive" -destination "generic/platform=iOS Simulator" CODE_SIGNING_ALLOWED=NO
	xcodebuild -create-xcframework -framework "$(SIMULATOR_ARCHIVE_PATH)$(EXTENSION_NAME).framework" -debug-symbols "$(SIMULATOR_ARCHIVE_DSYM_PATH)$(EXTENSION_NAME).framework.dSYM" -framework "$(IOS_ARCHIVE_PATH)$(EXTENSION_NAME).framework" -debug-symbols "$(IOS_ARCHIVE_DSYM_PATH)$(EXTENSION_NAME).framework.dSYM" -output "$(CURR_DIR)/build/$(TARGET_NAME_XCFRAMEWORK)"

zip:
	cd build && zip -r $(EXTENSION_NAME).xcframework.zip $(EXTENSION_NAME).xcframework/
	swift package compute-checksum build/$(EXTENSION_NAME).xcframework.zip

latest-version:
	(which jq)
	(pod spec cat AEPUserProfile | jq '.version' | tr -d '"')

version-podspec-local:
	(which jq)
	(pod ipc spec AEPUserProfile.podspec | jq '.version' | tr -d '"')

podspec-local-dependency-version:
	(which jq)
	(echo "AEPUserProfile:")
	(echo " -AEPService: $(shell pod ipc spec AEPUserProfile.podspec | jq '.dependencies.AEPServices[0]'| tr -d '"')")
	(echo " -AEPCore: $(shell pod ipc spec AEPUserProfile.podspec | jq '.dependencies.AEPCore[0]'| tr -d '"')")

version-source-code:
	(cat ./AEPUserProfile/Sources/UserProfileConstants.swift | egrep '\s*EXTENSION_VERSION\s*=\s*\"(.*)\"' | ruby -e "puts gets.scan(/\"(.*)\"/)[0] " | tr -d '"')

# make check-version VERSION=3.0.1
check-version:
	(sh ./script/version.sh $(VERSION))

test-SPM-integration:
	(sh ./script/test-SPM.sh)

build-swift6:
	xcodebuild build -workspace $(PROJECT_NAME).xcworkspace -scheme $(PROJECT_NAME) -destination 'generic/platform=iOS Simulator' AEPUSERPROFILE_SWIFT_VERSION=6.0

test-swift6-consumer:
	(sh ./Script/test-swift6-consumer.sh)

build-min-toolchain:
	xcodebuild build -workspace $(PROJECT_NAME).xcworkspace -scheme $(PROJECT_NAME) -destination 'generic/platform=iOS Simulator'

test-podspec:
	(sh ./script/test-podspec.sh)

pod-lint:
	(pod lib lint --allow-warnings --verbose --swift-version=5.10)