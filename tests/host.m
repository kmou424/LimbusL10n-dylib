#import "../src/LimbusCN.h"
#import <stdio.h>
#import <string.h>
#import <CoreText/CoreText.h>
#import <dlfcn.h>

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc != 3) return 2;
        void *library = dlopen("build/maccatalyst/LimbusCN.dylib", RTLD_NOW | RTLD_LOCAL);
        if (!library) { fprintf(stderr, "%s\n", dlerror()); return 3; }
        typeof(&LimbusCNOpenLanguage) openLanguage = dlsym(library, "LimbusCNOpenLanguage");
        if (!openLanguage) return 4;
        NSURL *documents = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
        NSURL *root = openLanguage(documents);
        if (!strcmp(argv[2], "off")) return root ? 5 : 0;
        if (!root || ![root.lastPathComponent isEqual:@"LLC_zh-CN"]) return 6;
        NSUInteger count = 0;
        for (NSString *path in [NSFileManager.defaultManager enumeratorAtPath:root.path]) @autoreleasepool {
            if (![path.pathExtension isEqual:@"json"]) continue;
            NSData *data = [NSData dataWithContentsOfURL:[root URLByAppendingPathComponent:path]];
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            if ([path isEqual:@"Info/version.json"]) {
                if (![json[@"version"] isEqual:@2026121801]) return 7;
            } else if (![json[@"dataList"] isKindOfClass:NSArray.class]) return 8;
            ++count;
        }
        if (count != 2420) return 9;
        NSURL *url = [root URLByAppendingPathComponent:@"Font/Context/ChineseFont.ttf"];
        CGDataProviderRef provider = CGDataProviderCreateWithURL((__bridge CFURLRef)url);
        if (!provider) return 10;
        CGFontRef face = CGFontCreateWithDataProvider(provider);
        CGDataProviderRelease(provider);
        if (!face) return 11;
        CTFontRef font = CTFontCreateWithGraphicsFont(face, 22, NULL, NULL);
        CGFontRelease(face);
        if (!font) return 12;
        NSString *name = CFBridgingRelease(CTFontCopyPostScriptName(font));
        UniChar sample[8];
        [@"中文简体龘，A9" getCharacters:sample range:NSMakeRange(0, 8)];
        CGGlyph glyphs[8];
        BOOL valid = CTFontGetGlyphsForCharacters(font, sample, glyphs, 8);
        CFRelease(font);
        if (!valid || ![name isEqual:@"Sarasa-Gothic-SC-Bold"]) return 13;
        printf("dlopen OK, %lu JSON, %s, 8 glyphs\n", (unsigned long)count, name.UTF8String);
        return 0;
    }
}
