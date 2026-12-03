SIMULATOR_DESTINATION ?= platform=iOS Simulator,name=iPhone 18 Pro
XCODEBUILD = xcodebuild -project MyCHU.xcodeproj -scheme MyCHU -configuration Debug CODE_SIGNING_ALLOWED=NO

.PHONY: build test

build:
	$(XCODEBUILD) -destination 'generic/platform=iOS Simulator' build

test:
	$(XCODEBUILD) -destination '$(SIMULATOR_DESTINATION)' -only-testing:MyCHUTests test
