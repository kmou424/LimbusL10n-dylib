#import "../src/LimbusL10n.h"
#import "../src/LanguageMatch.h"
#import <stdio.h>
#import <string.h>
#import <dlfcn.h>
#import <time.h>

static int checkGameVersions(void *library) {
    typeof(&LimbusL10nUnsupportedGameReason) reason = dlsym(library, "LimbusL10nUnsupportedGameReason");
    if (!reason) return 4;
    NSString *const game = @"com.ProjectMoon.LimbusCompany";
    NSString *const current = @"1.121.1";
    NSString *const build = @"1";
    const struct {
        const char *label;
        id __unsafe_unretained identifier, version, build;
        NSString * __unsafe_unretained expected;
    } cases[] = {
        {"supported", game, current, build, nil},
        {"old version", game, @"1.121.0", build, @"1.121.0 (1)"},
        {"new version", game, @"1.122.0", build, @"1.122.0 (1)"},
        {"unknown version", game, @"unknown", build, @"unknown (1)"},
        {"wrong build", game, current, @"2", @"1.121.1 (2)"},
        {"leading zero build", game, current, @"01", @"1.121.1 (01)"},
        {"wrong identifier", @"com.example.other", current, build, @"com.example.other"},
        {"case-changed identifier", @"com.projectmoon.LimbusCompany", current, build, @"com.projectmoon.LimbusCompany"},
        {"absent identifier", nil, current, build, @"CFBundleIdentifier"},
        {"absent version", game, nil, build, @"CFBundleShortVersionString"},
        {"absent build", game, current, nil, @"CFBundleVersion"},
        {"empty identifier", @"", current, build, @"CFBundleIdentifier"},
        {"empty version", game, @"", build, @"CFBundleShortVersionString"},
        {"empty build", game, current, @"", @"CFBundleVersion"},
        {"non-string identifier", @42, current, build, @"CFBundleIdentifier"},
        {"non-string version", game, @1.121, build, @"CFBundleShortVersionString"},
        {"numeric build", game, current, @1, @"CFBundleVersion"},
    };
    for (size_t i = 0; i < sizeof cases / sizeof *cases; ++i) {
        NSString *actual = reason(cases[i].identifier, cases[i].version, cases[i].build);
        NSString *expected = cases[i].expected;
        if (expected ? ![actual containsString:expected] : actual != nil) {
            fprintf(stderr, "%s: unexpected game check result\n", cases[i].label);
            return 7;
        }
    }
    printf("%zu game identity/version/build cases OK\n", sizeof cases / sizeof *cases);
    return 0;
}

static int checkReplacement(void) {
    const struct {
        NSString * __unsafe_unretained replace;
        int32_t language;
        BOOL available;
        NSString * __unsafe_unretained expected;
    } cases[] = {
        {nil, 0, NO, nil},
        {@"", 0, NO, nil},
        {@"KR", 0, YES, nil},
        {@"eN", 1, YES, nil},
        {@"jp", 2, YES, nil},
        {@"EN", 2, YES, @"JP does not match replace=EN"},
        {@"en-US", 1, YES, @"EN does not match replace=en-US"},
        {@"XY", 1, YES, @"EN does not match replace=XY"},
        {@"EN", 0, NO, @"returned no value"},
        {@"KR", 0, NO, @"returned no value"},
        {@"NONE", 3, YES, @"unexpected LOCALIZE_LANGUAGE 3"},
        {@"EN", -1, YES, @"unexpected LOCALIZE_LANGUAGE -1"},
        {@"EN", INT32_MAX, YES, @"unexpected LOCALIZE_LANGUAGE 2147483647"},
    };
    for (size_t i = 0; i < sizeof cases / sizeof *cases; ++i) {
        NSString *actual = LimbusL10nReplacementFailure(cases[i].replace, cases[i].available ? &cases[i].language : NULL);
        NSString *expected = cases[i].expected;
        if (expected ? ![actual containsString:expected] : actual != nil) {
            fprintf(stderr, "replace case %zu: unexpected match result\n", i + 1);
            return 8;
        }
    }
    printf("%zu built-in language matching cases OK\n", sizeof cases / sizeof *cases);
    return 0;
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        if (argc == 2 && !strcmp(argv[1], "replace")) return checkReplacement();
        BOOL versions = argc == 2 && !strcmp(argv[1], "versions");
        BOOL reject = argc == 3 && !strcmp(argv[2], "off");
        BOOL accept = argc == 4 && !strcmp(argv[2], "on");
        if (!versions && !reject && !accept) return 2;
        void *library = dlopen("build/maccatalyst/LimbusL10n.dylib", RTLD_NOW | RTLD_LOCAL);
        if (!library) { fprintf(stderr, "%s\n", dlerror()); return 3; }
        if (versions) return checkGameVersions(library);

        typeof(&LimbusL10nOpenLanguage) openLanguage = dlsym(library, "LimbusL10nOpenLanguage");
        if (!openLanguage) return 4;
        NSURL *documents = [NSURL fileURLWithPath:@(argv[1]) isDirectory:YES];
        uint64_t start = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        NSURL *root = openLanguage(documents);
        if (reject) {
            if (root) fprintf(stderr, "unexpected activation for %s\n", argv[1]);
            return root ? 5 : 0;
        }
        NSURL *languages = [documents URLByAppendingPathComponent:@"LimbusL10n/LimbusCompany_Data/Lang"
                                                        isDirectory:YES];
        NSURL *expected = [languages URLByAppendingPathComponent:@(argv[3]) isDirectory:YES];
        if (![root.path isEqualToString:expected.path]) {
            fprintf(stderr, "expected language resources in %s\n", argv[1]);
            return 6;
        }
        printf("dlopen OK, resources accepted in %.1f ms\n", (clock_gettime_nsec_np(CLOCK_UPTIME_RAW) - start) / 1e6);
        return 0;
    }
}
