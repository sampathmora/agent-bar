.PHONY: build test app generate run clean

build:
	swift build

test:
	swift test

generate:
	xcodegen generate

app: build
	./Scripts/build-app.sh

run: app
	open dist/Lookout.app

clean:
	swift package clean
	rm -rf dist Lookout.xcodeproj
