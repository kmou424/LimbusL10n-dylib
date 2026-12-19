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

static int checkReplacement(void *library) {
    typeof(&LimbusL10nReplacementFailure) failure = dlsym(library, "LimbusL10nReplacementFailure");
    if (!failure) return 4;
    NSString *const unavailable = @"active game language unavailable:";
    NSString *const missing = @"missing or unreadable LocalSave.LocalGameOptionData";
    NSString *const invalidJSON = @"invalid LocalSave.LocalGameOptionData JSON object";
    NSString *const unsaved = @"_isLangSaved must be true";
    NSString *const invalidLanguage = @"_language must be an integer";
    NSString *const unknownLanguage = @"unknown _language value";
    NSString *const korean = @"{\"_isLangSaved\":true,\"_language\":0}";
    NSString *const english = @"{\"_isLangSaved\":true,\"_language\":1}";
    NSString *const japanese = @"{\"_isLangSaved\":true,\"_language\":2}";
    NSString *const none = @"{\"_isLangSaved\":true,\"_language\":3}";
    const struct {
        NSString * __unsafe_unretained replace;
        NSString * __unsafe_unretained preference;
        NSString * __unsafe_unretained expected;
    } cases[] = {
        {nil, nil, nil},
        {@"", @"{", nil},
        {@"EN", nil, missing},
        {@"EN", @"{", invalidJSON},
        {@"EN", @"[]", invalidJSON},
        {@"EN", @"{\"_language\":1}", unsaved},
        {@"KR", @"{\"_isLangSaved\":false,\"_language\":0}", unsaved},
        {@"EN", @"{\"_isLangSaved\":1,\"_language\":1}", unsaved},
        {@"EN", @"{\"_isLangSaved\":\"true\",\"_language\":1}", unsaved},
        {@"KR", @"{\"_isLangSaved\":true}", invalidLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":true}", invalidLanguage},
        {@"KR", @"{\"_isLangSaved\":true,\"_language\":false}", invalidLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":\"1\"}", invalidLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":1.5}", invalidLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":1.000000000000000001}", invalidLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":1e0}", invalidLanguage},
        {@"KR", @"{\"_isLangSaved\":true,\"_language\":1e-400}", invalidLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":1e400}", unavailable},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":-1}", unknownLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":4}", unknownLanguage},
        {@"EN", @"{\"_isLangSaved\":true,\"_language\":4294967297}", unknownLanguage},
        {@"kr", korean, nil},
        {@"eN", english, nil},
        {@"jp", japanese, nil},
        {@"NoNe", none, nil},
        {@"EN", korean, @"KR does not match replace=EN"},
        {@"en-US", english, @"EN does not match replace=en-US"},
        {@"EN", japanese, @"JP does not match replace=EN"},
        {@"EN", none, @"NONE does not match replace=EN"},
    };
    for (size_t i = 0; i < sizeof cases / sizeof *cases; ++i) {
        NSString *actual = failure(cases[i].replace, cases[i].preference);
        NSString *expected = cases[i].expected;
        if (expected ? ![actual containsString:expected] : actual != nil) {
            fprintf(stderr, "replace case %zu: expected %s, got %s\n", i + 1,
                    expected ? expected.UTF8String : "a match", actual ? actual.UTF8String : "a match");
            return 8;
        }
    }
    printf("%zu saved language cases OK\n", sizeof cases / sizeof *cases);
    return 0;
}

int main(int argc, const char **argv) {
    @autoreleasepool {
        BOOL versions = argc == 2 && !strcmp(argv[1], "versions");
        BOOL replace = argc == 2 && !strcmp(argv[1], "replace");
        BOOL constructor = (argc == 3 || argc == 4) && !strcmp(argv[1], "constructor");
        BOOL reject = argc == 3 && !strcmp(argv[2], "off");
        BOOL accept = argc == 4 && !strcmp(argv[2], "on");
        if (!versions && !replace && !constructor && !reject && !accept) return 2;
        if (constructor) {
            NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                                   inDomains:NSUserDomainMask].firstObject;
            NSURL *expected = [NSURL fileURLWithPath:@(argv[2]) isDirectory:YES];
            if (![documents.URLByResolvingSymlinksInPath.path isEqualToString:expected.URLByResolvingSymlinksInPath.path]) {
                fprintf(stderr, "constructor fixture must use an isolated Documents directory\n");
                return 9;
            }
        }
        BOOL checkStartupLanguage = constructor && argc == 4;
        if (checkStartupLanguage) {
            NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
            [defaults removeVolatileDomainForName:NSArgumentDomain];
            [defaults setVolatileDomain:@{@"LocalSave.LocalGameOptionData": @(argv[3])} forName:NSArgumentDomain];
        }
        void *library = dlopen("build/maccatalyst/LimbusL10n.dylib", RTLD_NOW | RTLD_LOCAL);
        if (!library) { fprintf(stderr, "%s\n", dlerror()); return 3; }
        if (versions) {
            int status = checkGameIdentity(library);
            return status ? status : checkGameVersions(library);
        }
        if (replace) return checkReplacement(library);
        if (constructor) {
            if (checkStartupLanguage) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1]];
            return 0;
        }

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
