#import "../src/LimbusL10n.h"
#import "../src/LanguageMatch.h"
#import <stdio.h>
#import <string.h>
#import <dlfcn.h>
#import <time.h>

static int checkGameIdentity(void *library) {
    typeof(&LimbusL10nUnsupportedGameReason) reason = dlsym(library, "LimbusL10nUnsupportedGameReason");
    if (!reason) return 4;
    const struct {
        const char *label;
        id __unsafe_unretained identifier;
        NSString * __unsafe_unretained expected;
    } cases[] = {
        {"supported", @"com.ProjectMoon.LimbusCompany", nil},
        {"wrong identifier", @"com.example.other", @"com.example.other"},
        {"case-changed identifier", @"com.projectmoon.LimbusCompany", @"com.projectmoon.LimbusCompany"},
        {"absent identifier", nil, @"missing or invalid CFBundleIdentifier"},
        {"empty identifier", @"", @"missing or invalid CFBundleIdentifier"},
        {"non-string identifier", @42, @"missing or invalid CFBundleIdentifier"},
    };
    for (size_t i = 0; i < sizeof cases / sizeof *cases; ++i) {
        NSString *actual = reason(cases[i].identifier);
        NSString *expected = cases[i].expected;
        if (expected ? ![actual containsString:expected] : actual != nil) {
            fprintf(stderr, "%s: unexpected game identity check result\n", cases[i].label);
            return 7;
        }
    }
    printf("%zu game identity cases OK\n", sizeof cases / sizeof *cases);
    return 0;
}

static int checkGameVersions(void *library) {
    typeof(&LimbusL10nUntestedGameWarning) warning = dlsym(library, "LimbusL10nUntestedGameWarning");
    if (!warning) return 4;
    NSString *const version = @"1.121.1";
    NSString *const build = @"1";
    NSString *const invalidVersion = @"missing or invalid CFBundleShortVersionString (1)";
    NSString *const invalidBuild = @"1.121.1 (missing or invalid CFBundleVersion)";
    const struct {
        id __unsafe_unretained version, build;
        NSString * __unsafe_unretained expected;
    } cases[] = {
        {version, build, nil},
        {@"1.121.0", build, @"1.121.0 (1)"},
        {@"1.122.0", build, @"1.122.0 (1)"},
        {@"unknown", build, @"unknown (1)"},
        {version, @"2", @"1.121.1 (2)"},
        {version, @"01", @"1.121.1 (01)"},
        {nil, build, invalidVersion},
        {@"", build, invalidVersion},
        {@1.121, build, invalidVersion},
        {version, nil, invalidBuild},
        {version, @"", invalidBuild},
        {version, @1, invalidBuild},
    };
    for (size_t i = 0; i < sizeof cases / sizeof *cases; ++i) {
        NSString *expected = cases[i].expected;
        NSString *actual = warning(cases[i].version, cases[i].build);
        if (expected ? ![actual containsString:expected] : actual != nil) {
            fprintf(stderr, "version case %zu: unexpected diagnostic\n", i + 1);
            return 10;
        }
    }
    printf("%zu game version/build cases OK\n", sizeof cases / sizeof *cases);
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
        BOOL constructor = argc == 3 && !strcmp(argv[1], "constructor");
        BOOL reject = argc == 3 && !strcmp(argv[2], "off");
        BOOL accept = argc == 4 && !strcmp(argv[2], "on");
        if (!versions && !constructor && !reject && !accept) return 2;
        if (constructor) {
            NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                                   inDomains:NSUserDomainMask].firstObject;
            NSURL *expected = [NSURL fileURLWithPath:@(argv[2]) isDirectory:YES];
            if (![documents.URLByResolvingSymlinksInPath.path isEqualToString:expected.URLByResolvingSymlinksInPath.path]) {
                fprintf(stderr, "constructor fixture must use an isolated Documents directory\n");
                return 9;
            }
        }
        void *library = dlopen("build/maccatalyst/LimbusL10n.dylib", RTLD_NOW | RTLD_LOCAL);
        if (!library) { fprintf(stderr, "%s\n", dlerror()); return 3; }
        if (versions) {
            int status = checkGameIdentity(library);
            return status ? status : checkGameVersions(library);
        }
        if (constructor) return 0;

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
