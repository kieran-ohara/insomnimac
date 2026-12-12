.PHONY: build test

APP := .build/Insomnimac.app

build:
	swift build -c release
	mkdir -p "$(APP)/Contents/MacOS" "$(APP)/Contents/Resources"
	cp .build/release/insomnimac "$(APP)/Contents/MacOS/insomnimac"
	cp packaging/Info.plist "$(APP)/Contents/Info.plist"
	cp assets/Insomnimac-Owl.icns "$(APP)/Contents/Resources/Insomnimac.icns"
	codesign --force --sign - "$(APP)"

test:
	swift test
