.PHONY: build test app run release icon clean
build:
	swift build
# Command Line Tools (no Xcode) ship Swift Testing outside the default search paths.
CLT_DEV := /Library/Developer/CommandLineTools/Library/Developer
TEST_FLAGS := $(if $(wildcard $(CLT_DEV)/Frameworks/Testing.framework),-Xswiftc -F$(CLT_DEV)/Frameworks -Xlinker -F$(CLT_DEV)/Frameworks -Xlinker -rpath -Xlinker $(CLT_DEV)/Frameworks -Xlinker -rpath -Xlinker $(CLT_DEV)/usr/lib)
test:
	swift test $(TEST_FLAGS)
app:
	./scripts/bundle.sh
release:
	./scripts/bundle.sh --zip
icon:
	swift scripts/make-icon.swift
run: app
	open build/ClaudeNotch.app
clean:
	rm -rf .build build
