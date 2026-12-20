BUILD ?= .build
APP = $(BUILD)/Accessory Bar.app
INSTALLED = /Applications/Accessory Bar.app
LOCAL_IDENTITY = Accessory Bar Local Signing
SIGNING_IDENTITY ?= $(LOCAL_IDENTITY)
SWIFT = $(DEVELOPER)/Toolchains/XcodeDefault.xctoolchain/usr/bin/swiftc
DEVELOPER ?= $(shell xcode-select -p)
SDK = $(DEVELOPER)/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk
FLAGS = -sdk "$(SDK)" -target $(shell uname -m)-apple-macos14.0 -module-cache-path "$(BUILD)/Modules"

.PHONY: build setup-signing install test run

build:
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp Resources/AccessoryBar.icns "$(APP)/Contents/Resources/"
	cp Resources/Info.plist "$(APP)/Contents/Info.plist"
	"$(SWIFT)" $(FLAGS) -O Sources/*.swift -o "$(APP)/Contents/MacOS/AccessoryBar"
	/usr/bin/codesign --force --sign "$(SIGNING_IDENTITY)" "$(APP)"
	/usr/bin/codesign --verify --strict "$(APP)"

setup-signing:
	/bin/sh setup-signing.sh "$(LOCAL_IDENTITY)"

install: build
	@if test -d "$(INSTALLED)"; then \
		requirement=$$(/usr/bin/codesign -d -r- "$(INSTALLED)" 2>/dev/null | sed -n 's/^designated => //p'); \
		test -n "$$requirement" && /usr/bin/codesign --verify --strict -R="$$requirement" "$(APP)" || \
			{ echo "Signing identity changed. Keeping the installed app." >&2; exit 1; }; \
		/usr/bin/osascript -e 'if application id "local.artin.AccessoryBar" is running then tell application id "local.artin.AccessoryBar" to quit'; \
	fi
	/usr/bin/ditto "$(APP)" "$(INSTALLED)"
	/usr/bin/codesign --verify --strict "$(INSTALLED)"
	/usr/bin/open "$(INSTALLED)"

test:
	mkdir -p "$(BUILD)"
	"$(SWIFT)" $(FLAGS) $(filter-out Sources/App.swift,$(wildcard Sources/*.swift)) Tests/*.swift -o "$(BUILD)/Tests"
	"$(BUILD)/Tests"

run: build
	open "$(APP)"
