SHELL := /bin/sh
CATALYST_CLANG := sdk=$$(xcrun --sdk macosx --show-sdk-path) && xcrun clang -target arm64-apple-ios15.0-macabi -isysroot "$$sdk" -iframework "$$sdk/System/iOSSupport/System/Library/Frameworks" -L"$$sdk/System/iOSSupport/usr/lib"
IOS_CLANG := sdk=$$(xcrun --sdk iphoneos --show-sdk-path) && xcrun clang -target arm64-apple-ios15.0 -isysroot "$$sdk"
FLAGS := -fobjc-arc -fblocks -O2 -Wall -Wextra -Werror -framework Foundation
LIB := -dynamiclib -install_name @rpath/LimbusCN.dylib -framework CoreText -framework CoreGraphics

.PHONY: all test package package-only
all: build/maccatalyst/LimbusCN.dylib build/ios/LimbusCN.dylib

package: all
package package-only: export VERSION := $(VERSION)
package package-only:
	python3 scripts/package.py

build/maccatalyst/LimbusCN.dylib: src/LimbusCN.m src/LimbusCN.h Makefile
	mkdir -p $(@D)
	$(CATALYST_CLANG) $(FLAGS) $(LIB) $< -o $@

build/ios/LimbusCN.dylib: src/LimbusCN.m src/LimbusCN.h Makefile
	mkdir -p $(@D)
	$(IOS_CLANG) $(FLAGS) $(LIB) $< -o $@

build/host: tests/host.m src/LimbusCN.h Makefile
	mkdir -p $(@D)
	$(CATALYST_CLANG) $(FLAGS) -Isrc $< -o $@

test: all build/host
	sh tests/resources.sh "$(DOCUMENTS)"
