BUILD ?= .build
APP = $(BUILD)/Accessory Bar.app
SWIFT = $(DEVELOPER)/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc
DEVELOPER ?= $(shell xcode-select -p)
SDK = $(DEVELOPER)/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk
FLAGS = -sdk "$(SDK)" -target $(shell uname -m)-apple-macos14.0 -module-cache-path "$(BUILD)/Modules"

.PHONY: build test run

build:
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp Resources/AccessoryBar.icns "$(APP)/Contents/Resources/"
	cp Resources/Info.plist "$(APP)/Contents/Info.plist"
	"$(SWIFT)" $(FLAGS) -O Sources/*.swift -o "$(APP)/Contents/MacOS/AccessoryBar"
	codesign --force --sign - "$(APP)"

test:
	mkdir -p "$(BUILD)"
	"$(SWIFT)" $(FLAGS) Sources/Battery.swift Sources/Devices.swift Sources/Monitor.swift Sources/Views.swift Tests/*.swift -o "$(BUILD)/Tests"
	"$(BUILD)/Tests"

run: build
	open "$(APP)"
