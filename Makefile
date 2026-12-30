APP := build/Abuzz.app
SOURCES := $(wildcard Sources/*.swift)
FLAGS := -swift-version 5 -import-objc-header Sources/ToneControl.h build/ToneControl.o

.PHONY: build test install uninstall clean
build: $(APP)

$(APP): $(SOURCES) build/ToneControl.o Resources/Info.plist build/Abuzz.icns Makefile
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	swiftc -O -parse-as-library -target $(shell uname -m)-apple-macos14.0 \
		$(FLAGS) $(SOURCES) -o $(APP)/Contents/MacOS/Abuzz
	cp Resources/Info.plist $(APP)/Contents/
	cp build/Abuzz.icns $(APP)/Contents/Resources/
	codesign --force --sign - $(APP)

build/ToneControl.o: Sources/ToneControl.c Sources/ToneControl.h
	mkdir -p build
	clang -O2 -mmacosx-version-min=14.0 -c $< -o $@

build/Abuzz.icns: Sources/SpeakerIcon.swift scripts/make-icon/main.swift
	mkdir -p build
	swiftc $^ -o build/make-icon
	build/make-icon build/Abuzz.iconset
	iconutil -c icns build/Abuzz.iconset -o $@

# Uses pretend speakers, so nothing is played.
test: build/ToneControl.o
	swiftc $(FLAGS) $(filter-out Sources/AbuzzApp.swift Sources/PanelView.swift,$(SOURCES)) $(wildcard Tests/*.swift) -o build/tests
	build/tests

install: build
	-pkill -x Abuzz && sleep 1
	rm -rf /Applications/Abuzz.app
	cp -R $(APP) /Applications/
	open /Applications/Abuzz.app

# Removes the app. Turn off "Open at login" first.
uninstall:
	-pkill -x Abuzz && sleep 1
	rm -rf /Applications/Abuzz.app

clean:
	rm -rf build
