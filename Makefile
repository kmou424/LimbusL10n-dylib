SHELL := /bin/sh
CATALYST_CLANG := sdk=$$(xcrun --sdk macosx --show-sdk-path) && xcrun clang -target arm64-apple-ios15.0-macabi -isysroot "$$sdk" -iframework "$$sdk/System/iOSSupport/System/Library/Frameworks" -L"$$sdk/System/iOSSupport/usr/lib"
IOS_CLANG := sdk=$$(xcrun --sdk iphoneos --show-sdk-path) && xcrun clang -target arm64-apple-ios15.0 -isysroot "$$sdk"
FLAGS := -fobjc-arc -fblocks -O2 -Wall -Wextra -Werror -framework Foundation
LIB := -dynamiclib -install_name @rpath/LimbusL10n.dylib -framework CoreText -framework CoreGraphics

.PHONY: all test package package-only
all: build/maccatalyst/LimbusL10n.dylib build/ios/LimbusL10n.dylib

package: all
package package-only: export VERSION := $(VERSION)
package package-only:
	python3 scripts/package.py

build/maccatalyst/LimbusL10n.dylib: src/LimbusL10n.m src/LimbusL10n.h src/LanguageMatch.h Makefile
	mkdir -p $(@D)
	$(CATALYST_CLANG) $(FLAGS) $(LIB) $< -o $@

build/ios/LimbusL10n.dylib: src/LimbusL10n.m src/LimbusL10n.h src/LanguageMatch.h Makefile
	mkdir -p $(@D)
	$(IOS_CLANG) $(FLAGS) $(LIB) $< -o $@

build/host: tests/host.m src/LimbusL10n.h src/LanguageMatch.h Makefile
	mkdir -p $(@D)
	$(CATALYST_CLANG) $(FLAGS) -Isrc $< -o $@

test: all build/host
	sh tests/resources.sh "$(DOCUMENTS)"
