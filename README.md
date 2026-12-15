# AEPUserProfile

[![SPM](https://img.shields.io/github/v/release/adobe/aepsdk-userprofile-ios?label=SPM&logo=apple&logoColor=white&color=orange&sort=semver)](https://github.com/adobe/aepsdk-userprofile-ios/releases)
[![Build](https://github.com/adobe/aepsdk-userprofile-ios/actions/workflows/build.yml/badge.svg)](https://github.com/adobe/aepsdk-userprofile-ios/actions/workflows/build.yml)
[![Code Coverage](https://img.shields.io/codecov/c/github/adobe/aepsdk-userprofile-ios/main.svg?label=Coverage&logo=codecov)](https://codecov.io/gh/adobe/aepsdk-userprofile-ios/branch/main)

## About this project

The Adobe Experience Platform UserProfile Mobile Extension is an extension for the [Adobe Experience Platform SDK](https://github.com/Adobe-Marketing-Cloud/acp-sdks).

To learn more about this extension, read [Adobe Experience Platform Profile Mobile Extension](https://aep-sdks.gitbook.io/docs/v/AEP-Edge-Docs/).

## Requirements
- Xcode 15.3 (or newer)
- Swift 5.10 (or newer)

## Installation

AEPUserProfile is distributed through [Swift Package Manager](https://github.com/apple/swift-package-manager) only. CocoaPods is no longer supported.

### [Swift Package Manager](https://github.com/apple/swift-package-manager)

To add the AEPUserProfile Package to your application, from the Xcode menu select:

`File > Swift Packages > Add Package Dependency...`

Enter the URL for the AEPUserProfile package repository: `https://github.com/adobe/aepsdk-userprofile-ios.git`.

When prompted, input a specific version or a range of versions for Version rule. 

Alternatively, if your project has a `Package.swift` file, you can add AEPUserProfile directly to your dependencies:

```
dependencies: [
    .package(url: "https://github.com/adobe/aepsdk-userprofile-ios.git", .upToNextMajor(from: "5.0.0")),
],
targets: [
    .target(name: "YourTarget",
            dependencies: ["AEPUserProfile"],
	    path: "your/path")
]
```

### Binaries

To generate an `AEPUserProfile.xcframework`, run the following command:

```
make archive
```

## Development

The first time you clone or download the project, download the released AEPCore XCFrameworks used by the release framework project:

~~~
make setup-deps
~~~

#### Open the Xcode project
Open the framework project in Xcode by running the following command from the root directory of the repository:

~~~
make open
~~~

Tests live in a separate SPM test project (`TestApps/AEPUserProfileSPMTests`) that consumes the local package and AEPTestUtils by URL; the sample app lives in `SampleApps`. Open them with `make open-tests` and `make open-app`.

#### Command line integration

You can run the unit and functional test suites from command line:

~~~
make test
~~~

Other useful targets: `make unit-test-ios`, `make functional-test-ios`, `make integration-test-ios` (live rules E2E), `make archive`, `make build-sample-apps`, `make build-swift6`, `make test-swift6-consumer`, `make test-SPM-integration`, `make check-test-setup`.

#### Kept until aepsdk-commons is fixed

The shared `adobe/aepsdk-commons` workflows still assume CocoaPods in a few places. Until [aepsdk-commons#219](https://github.com/adobe/aepsdk-commons/pull/219) is merged and released, this repo keeps a stub `Gemfile` (only so the commons setup action can run `bundle install`) and the no-op `make ci-pod-install` / `make test-podspec` targets. They do not install or publish anything.

## Contributing

Contributions are welcomed! Read the [Contributing Guide](./.github/CONTRIBUTING.md) for more information.

## Licensing

This project is licensed under the Apache V2 License. See [LICENSE](LICENSE) for more information.
