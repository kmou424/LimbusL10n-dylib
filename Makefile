SHELL := /bin/sh
MAC_SDK := $(shell xcrun --sdk macosx --show-sdk-path)
IOS_SDK := $(shell xcrun --sdk iphoneos --show-sdk-path)
CATALYST := -target arm64-apple-ios15.0-macabi -isysroot $(MAC_SDK) -iframework $(MAC_SDK)/System/iOSSupport/System/Library/Frameworks -L$(MAC_SDK)/System/iOSSupport/usr/lib
IOS := -target arm64-apple-ios15.0 -isysroot $(IOS_SDK)
FLAGS := -fobjc-arc -fblocks -O2 -Wall -Wextra -Werror -framework Foundation
LIB := -dynamiclib -install_name @rpath/LimbusCN.dylib

.PHONY: all test
all: build/maccatalyst/LimbusCN.dylib build/ios/LimbusCN.dylib

build/maccatalyst/LimbusCN.dylib: src/LimbusCN.m src/LimbusCN.h Makefile
	mkdir -p $(@D)
	xcrun clang $(CATALYST) $(FLAGS) $(LIB) $< -o $@

build/ios/LimbusCN.dylib: src/LimbusCN.m src/LimbusCN.h Makefile
	mkdir -p $(@D)
	xcrun clang $(IOS) $(FLAGS) $(LIB) $< -o $@

build/host: tests/host.m src/LimbusCN.h Makefile
	mkdir -p $(@D)
	xcrun clang $(CATALYST) $(FLAGS) -framework CoreText -framework CoreGraphics -Isrc $< -o $@

test: all build/host
	sh tests/resources.sh "$(DOCUMENTS)"
