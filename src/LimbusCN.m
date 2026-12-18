#import "LimbusCN.h"
#import <CommonCrypto/CommonDigest.h>
#import <dlfcn.h>
#import <sys/stat.h>
#import <string.h>

static NSString *const language = @"LLC_zh-CN";
static NSString *const fontPath = @"Font/Context/ChineseFont.ttf";

static BOOL isDirectory(NSURL *url) {
    struct stat st;
    return lstat(url.fileSystemRepresentation, &st) == 0 && S_ISDIR(st.st_mode);
}

NSURL *LimbusCNOpenLanguage(NSURL *documents) {
    if (!documents.isFileURL) return nil;
    NSURL *root = documents;
    for (NSString *part in @[@"LimbusCN", @"LimbusCompany_Data", @"Lang", language]) {
        root = [root URLByAppendingPathComponent:part isDirectory:YES];
        if (!isDirectory(root)) return nil;
    }

    // Pin names and bytes together. This also catches incomplete extractions,
    // mixed releases and edits without reserializing any of the game's JSON.
    static const unsigned char expected[] = {
        0x6d,0x1b,0x2c,0xd3,0xc2,0xc4,0x23,0x15,0xdf,0xd4,0x9f,0x0f,0xe3,0xe7,0xfc,0x04,
        0xa3,0x66,0xa4,0x58,0x5e,0xb7,0xbf,0x73,0x6b,0xad,0xdf,0xc6,0xbc,0x33,0x7c,0x16
    };
    NSFileManager *fm = NSFileManager.defaultManager;
    NSDirectoryEnumerator *entries = [fm enumeratorAtPath:root.path];
    NSMutableArray<NSString *> *files = [NSMutableArray arrayWithCapacity:2422];
    for (NSString *name in entries) {
        if ([name.lastPathComponent isEqualToString:@".DS_Store"]) continue;
        if ([entries.fileAttributes.fileType isEqual:NSFileTypeDirectory]) continue;
        if (![entries.fileAttributes.fileType isEqual:NSFileTypeRegular] || files.count >= 2422) return nil;
        [files addObject:name];
    }
    if (files.count != 2422) return nil;
    [files sortUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return [a compare:b options:NSLiteralSearch];
    }];
    CC_SHA256_CTX hash;
    CC_SHA256_Init(&hash);
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    NSUInteger remaining = 48390424;
    for (NSString *name in files) @autoreleasepool {
        NSURL *url = [root URLByAppendingPathComponent:name];
        struct stat st;
        if (lstat(url.fileSystemRepresentation, &st) || !S_ISREG(st.st_mode) ||
            st.st_size < 0 || (uint64_t)st.st_size > remaining) return nil;
        NSData *data = [NSData dataWithContentsOfURL:url options:NSDataReadingMappedIfSafe error:NULL];
        if (!data || data.length != (NSUInteger)st.st_size) return nil;
        remaining -= data.length;
        const char *path = name.UTF8String;
        CC_SHA256_Update(&hash, path, (CC_LONG)strlen(path) + 1);
        CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
        CC_SHA256_Update(&hash, digest, sizeof digest);
    }
    CC_SHA256_Final(digest, &hash);
    return !remaining && !memcmp(digest, expected, sizeof digest) ? root : nil;
}

// Resolve against the already loaded framework. No code addresses or managed
// object offsets are carried over from the inspected build.
typedef void *Ref;
#define API(result, name, ...) \
    result (*name)(__VA_ARGS__) = dlsym(handle, "il2cpp_" #name); \
    if (!name) return Rejected

typedef enum { Waiting, Rejected, Active } State;

static State activate(void *handle, NSURL *root) {
    API(Ref, domain_get, void);
    API(Ref, thread_current, void);
    API(Ref, domain_assembly_open, Ref, const char *);
    API(Ref, assembly_get_image, Ref);
    API(Ref, class_from_name, Ref, const char *, const char *);
    API(Ref, class_get_method_from_name, Ref, const char *, int);
    API(Ref, class_get_field_from_name, Ref, const char *);
    API(Ref, class_from_type, Ref);
    API(Ref, field_get_type, Ref);
    API(int, field_get_flags, Ref);
    API(Ref, object_get_class, Ref);
    API(Ref, object_unbox, Ref);
    API(Ref, string_new, const char *);
    API(Ref, runtime_invoke, Ref, Ref, Ref *, Ref *);
    API(void, field_set_value, Ref, Ref, Ref);
    API(void, field_static_set_value, Ref, Ref);

    Ref domain = domain_get();
    if (!domain || !thread_current()) return Waiting;
    Ref core = domain_assembly_open(domain, "UnityEngine.CoreModule.dll");
    Ref game = domain_assembly_open(domain, "Assembly-CSharp.dll");
    if (!core || !game) return Waiting;
    Ref app = class_from_name(assembly_get_image(core), "UnityEngine", "Application");
    Ref playing = app ? class_get_method_from_name(app, "get_isPlaying", 0) : NULL;
    if (!playing) return Rejected;
    Ref exception = NULL;
    Ref ready = runtime_invoke(playing, NULL, NULL, &exception);
    if (exception || !ready) return Rejected;
    if (!*(bool *)object_unbox(ready)) return Waiting;

    const char *ns = "ProjectMoon.CustomLocalization";
    Ref image = assembly_get_image(game);
    Ref manager = class_from_name(image, ns, "CustomLocalizeManager");
    Ref result = class_from_name(image, ns, "SearchResult");
    if (!manager || !result) return Rejected;
    Ref data = class_get_field_from_name(manager, "_data");
    Ref usingCustom = class_get_method_from_name(manager, "IsUsing", 0);
    Ref load = class_get_method_from_name(manager, "TryLoadFont", 5);
    Ref empty = class_get_method_from_name(result, "GetEmptyInited", 0);
    Ref get = class_get_method_from_name(manager, "Get", 0);
    if (!data || !(field_get_flags(data) & 0x10) || class_from_type(field_get_type(data)) != result ||
        !usingCustom || !load || !empty || !get) return Rejected;
    Ref inUse = runtime_invoke(usingCustom, NULL, NULL, &exception);
    if (exception || !inUse || *(bool *)object_unbox(inUse)) return Rejected;

    // Work on a boxed copy. Publish only once both font slots and the full
    // path are ready. The upstream Title directory is intentionally empty.
    Ref original = runtime_invoke(get, NULL, NULL, &exception);
    if (exception || !original || object_get_class(original) != result) return Rejected;
    Ref boxed = runtime_invoke(empty, NULL, NULL, &exception);
    if (exception || !boxed || object_get_class(boxed) != result) return Rejected;
    const char *names[] = {"<TitleFont>k__BackingField", "<ContextFont>k__BackingField",
                           "<CustomDirectory>k__BackingField", "<Key>k__BackingField", "_isDataExist"};
    Ref fields[5];
    for (int i = 0; i < 5; ++i) {
        fields[i] = class_get_field_from_name(result, names[i]);
        if (!fields[i] || (field_get_flags(fields[i]) & 0x10)) return Rejected;
    }
    Ref path = string_new([root URLByAppendingPathComponent:fontPath].path.UTF8String);
    Ref folder = string_new(root.path.UTF8String);
    Ref key = string_new(language.UTF8String);
    if (!path || !folder || !key) return Rejected;
    int pointSize = 78, padding = 5, atlas = 2048;
    Ref font = NULL;
    Ref args[] = {path, &pointSize, &padding, &atlas, &font};
    Ref loaded = runtime_invoke(load, NULL, args, &exception);
    if (exception || !loaded || !*(bool *)object_unbox(loaded) || !font) return Rejected;
    bool exists = true;
    Ref values[] = {font, font, folder, key, &exists};
    for (int i = 0; i < 5; ++i) field_set_value(boxed, fields[i], values[i]);
    field_static_set_value(data, object_unbox(boxed));
    inUse = runtime_invoke(usingCustom, NULL, NULL, &exception);
    if (!exception && inUse && *(bool *)object_unbox(inUse)) return Active;
    field_static_set_value(data, object_unbox(original));
    return Rejected;
}

static void start(NSURL *root, unsigned attempts) {
    NSString *binary = [NSBundle.mainBundle.privateFrameworksPath
        stringByAppendingPathComponent:@"UnityFramework.framework/UnityFramework"];
    void *handle = dlopen(binary.fileSystemRepresentation, RTLD_NOLOAD | RTLD_LAZY);
    State state = handle ? activate(handle, root) : Waiting;
    if (handle) dlclose(handle);
    if (state == Waiting && attempts) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 16 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            start(root, attempts - 1);
        });
    } else {
        NSLog(@"LimbusCN: %@", state == Active ? @"language registered" : @"Unity localization unavailable");
    }
}

__attribute__((constructor)) static void initializeLanguage(void) {
    @autoreleasepool {
        NSBundle *bundle = NSBundle.mainBundle;
        if (![bundle.bundleIdentifier isEqual:@"com.ProjectMoon.LimbusCompany"] ||
            ![[bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"] isEqual:@"1.121.1"] ||
            ![[bundle objectForInfoDictionaryKey:@"CFBundleVersion"] isEqual:@"1"]) return;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                                   inDomains:NSUserDomainMask].firstObject;
            NSURL *root = LimbusCNOpenLanguage(documents);
            if (!root) {
                NSLog(@"LimbusCN: expected original 2026121801 text and font in Documents/LimbusCN");
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{ start(root, 600); });
        });
    }
}
