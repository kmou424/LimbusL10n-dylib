#import "LimbusL10n.h"
#import "LanguageMatch.h"
#import <CoreText/CoreText.h>
#import <dirent.h>
#import <dlfcn.h>
#import <errno.h>
#import <fcntl.h>
#import <math.h>
#import <string.h>
#import <strings.h>
#import <sys/stat.h>
#import <unistd.h>

// Leave headroom for new releases while bounding disk reads, parsing and directory traversal.
static const unsigned maxEntries = 16384;
static const unsigned maxDepth = 16;
static const off_t maxJSONBytes = 8 * 1024 * 1024;
static const off_t maxFileBytes = 64 * 1024 * 1024;
static const off_t maxTotalBytes = 256 * 1024 * 1024;
static const int directoryFlags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC;

static NSString *const jsonPaths[] = {
    @"Info/version.json", @"MainUIText.json", @"StoryData/1D101A.json",
};
typedef enum { Version, MainText, Story, Font, Other } Resource;

typedef struct {
    unsigned entries;
    unsigned found;
    off_t bytes;
    NSString * __unsafe_unretained fontPath;
} ResourceScan;

static NSData *readResource(int parent, const char *name, const struct stat *expected) {
    int fd = openat(parent, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) return nil;
    struct stat st;
    NSMutableData *data = nil;
    if (!fstat(fd, &st) && S_ISREG(st.st_mode) && st.st_nlink == 1 &&
        st.st_dev == expected->st_dev && st.st_ino == expected->st_ino &&
        st.st_size == expected->st_size) {
        data = [NSMutableData dataWithLength:(NSUInteger)st.st_size];
        uint8_t *bytes = data.mutableBytes;
        size_t remaining = data.length;
        while (remaining) {
            ssize_t length = read(fd, bytes, remaining);
            if (length < 0 && errno == EINTR) continue;
            if (length <= 0) { data = nil; break; }
            bytes += length;
            remaining -= (size_t)length;
        }
    }
    close(fd);
    return data;
}

static BOOL isNumber(id value) {
    return [value isKindOfClass:NSNumber.class] &&
           CFGetTypeID((__bridge CFTypeRef)value) != CFBooleanGetTypeID();
}

static BOOL isValidJSON(NSData *data, Resource resource) {
    id contents = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    if (![contents isKindOfClass:NSDictionary.class]) return NO;
    if (resource == Version) {
        id version = contents[@"version"], notice = contents[@"notice"];
        if (!isNumber(version)) return NO;
        double number = [version doubleValue];
        return isfinite(number) && number > 0 && number == trunc(number) &&
               (!notice || [notice isKindOfClass:NSString.class]);
    }
    NSArray *entries = contents[@"dataList"];
    if (![entries isKindOfClass:NSArray.class]) return NO;
    if ((resource == MainText || resource == Story) && !entries.count) return NO;
    for (id entry in entries) {
        if (![entry isKindOfClass:NSDictionary.class]) return NO;
        if (resource == MainText || resource == Story) {
            id identifier = entry[@"id"];
            BOOL validID = resource == MainText
                ? [identifier isKindOfClass:NSString.class] && [identifier length] > 0
                : isNumber(identifier);
            if (!validID || ![entry[@"content"] isKindOfClass:NSString.class]) return NO;
        }
    }
    return YES;
}

static uint32_t readBE32(const uint8_t *bytes) {
    uint32_t value;
    memcpy(&value, bytes, sizeof value);
    return CFSwapInt32BigToHost(value);
}

static BOOL isOutlineFont(NSData *data, BOOL openType) {
    const uint8_t *bytes = data.bytes;
    size_t size = data.length;
    if (size < 12 || readBE32(bytes) != (openType ? 0x4F54544F : 0x00010000)) return NO;
    unsigned tables = ((unsigned)bytes[4] << 8) | bytes[5];
    size_t directoryEnd = 12 + 16 * tables;
    if (!tables || directoryEnd > size) return NO;
    for (size_t record = 12; record < directoryEnd; record += 16) {
        uint32_t offset = readBE32(bytes + record + 8);
        uint32_t length = readBE32(bytes + record + 12);
        if (offset < directoryEnd || offset > size || length > size - offset) return NO;
    }

    // The standalone SFNT header includes a checksum adjustment for the entire font.
    uint32_t checksum = 0;
    size_t alignedSize = size & ~(size_t)3;
    for (size_t offset = 0; offset < alignedSize; offset += 4) {
        checksum += readBE32(bytes + offset);
    }
    if (size != alignedSize) {
        uint8_t tail[4] = {0};
        memcpy(tail, bytes + alignedSize, size - alignedSize);
        checksum += readBE32(tail);
    }
    return checksum == 0xB1B0AFBA;
}

static BOOL isValidFont(NSData *data, NSString *path) {
    if (!isOutlineFont(data, [path.pathExtension.lowercaseString isEqualToString:@"otf"])) return NO;
    CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)data);
    if (!provider) return NO;
    CGFontRef face = CGFontCreateWithDataProvider(provider);
    CGDataProviderRelease(provider);
    if (!face) return NO;
    CTFontRef font = CTFontCreateWithGraphicsFont(face, 22, NULL, NULL);
    CGFontRelease(face);
    if (!font) return NO;
    const UniChar sample[] = {'A', '9'};
    CGGlyph glyphs[2];
    BOOL valid = CTFontGetGlyphsForCharacters(font, sample, glyphs, 2);
    for (size_t i = 0; valid && i < 2; ++i) {
        CGPathRef outline = CTFontCreatePathForGlyph(font, glyphs[i], NULL);
        valid = outline && !CGPathIsEmpty(outline);
        if (outline) CGPathRelease(outline);
    }
    CFRelease(font);
    return valid;
}

static NSString *scanDirectory(int fd, NSString *relative, unsigned depth, ResourceScan *scan);

static NSString *scanEntry(int parent, const char *name, NSString *relative, unsigned depth, ResourceScan *scan) {
    NSString *component = @(name);
    if (!component) return @"resource filename is not UTF-8";
    NSString *path = [relative stringByAppendingPathComponent:component];
    if (++scan->entries > maxEntries) return @"too many resource entries";

    struct stat st;
    if (fstatat(parent, name, &st, AT_SYMLINK_NOFOLLOW)) {
        return [@"cannot inspect: " stringByAppendingString:path];
    }
    const char *extension = strrchr(name, '.');
    BOOL json = extension && !strcasecmp(extension, ".json");
    Resource resource = [path isEqualToString:scan->fontPath] ? Font : Other;
    if (json) {
        for (unsigned i = 0; i < Font; ++i) {
            if ([path isEqualToString:jsonPaths[i]]) { resource = (Resource)i; break; }
        }
    }
    if (S_ISDIR(st.st_mode) && !json && resource == Other) {
        if (depth >= maxDepth) return @"resource directories are too deep";
        int child = openat(parent, name, directoryFlags);
        if (child < 0) return [@"cannot open directory: " stringByAppendingString:path];
        return scanDirectory(child, path, depth + 1, scan);
    }
    if (!S_ISREG(st.st_mode) || st.st_nlink != 1) {
        return [@"expected a regular file with one link: " stringByAppendingString:path];
    }
    if (st.st_size < 0 || st.st_size > (json ? maxJSONBytes : maxFileBytes)) {
        return [@"resource file exceeds size limit: " stringByAppendingString:path];
    }
    if (st.st_size > maxTotalBytes - scan->bytes) return @"resources exceed total size limit";
    scan->bytes += st.st_size;
    if (!json && resource != Font) return nil;

    NSData *data = readResource(parent, name, &st);
    if (!data.length) return [@"empty or unreadable resource: " stringByAppendingString:path];
    if (resource == Font ? !isValidFont(data, path) : !isValidJSON(data, resource)) {
        NSString *message = resource == Font ? @"invalid font: " : @"invalid language JSON: ";
        return [message stringByAppendingString:path];
    }
    if (resource != Other) scan->found |= 1U << resource;
    return nil;
}

// fdopendir owns the descriptor. Inspect each child relative to its verified parent.
static NSString *scanDirectory(int fd, NSString *relative, unsigned depth, ResourceScan *scan) {
    DIR *directory = fdopendir(fd);
    if (!directory) {
        close(fd);
        return [@"cannot enumerate resource directory: " stringByAppendingString:relative];
    }
    NSString *failure = nil;
    while (!failure) @autoreleasepool {
        errno = 0;
        struct dirent *entry = readdir(directory);
        if (!entry) {
            if (errno) failure = [@"cannot read resource directory: " stringByAppendingString:relative];
            break;
        }
        const char *name = entry->d_name;
        if (!strcmp(name, ".") || !strcmp(name, "..")) continue;
        failure = scanEntry(fd, name, relative, depth, scan);
    }
    closedir(directory);
    return failure;
}

static BOOL isNonemptyString(id value) {
    return [value isKindOfClass:NSString.class] && [value length] > 0;
}

static BOOL isSafeComponent(NSString *component) {
    return isNonemptyString(component) && ![component hasPrefix:@"."] &&
           ![component containsString:@"/"] && ![component containsString:@"\\"] &&
           [component rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound &&
           component.fileSystemRepresentation != NULL;
}

static BOOL isFontPath(NSString *path) {
    NSArray<NSString *> *parts = [path componentsSeparatedByString:@"/"];
    if (parts.count > maxDepth + 1) return NO;
    for (NSString *part in parts) {
        if (!isSafeComponent(part)) return NO;
    }
    NSString *extension = path.pathExtension.lowercaseString;
    return [extension isEqualToString:@"ttf"] || [extension isEqualToString:@"otf"];
}

static NSDictionary *readConfig(int fd) {
    const char *name = "config.json";
    struct stat st;
    if (fstatat(fd, name, &st, AT_SYMLINK_NOFOLLOW) || !S_ISREG(st.st_mode) || st.st_nlink != 1 ||
        st.st_size <= 0 || st.st_size > maxJSONBytes) return nil;
    NSData *data = readResource(fd, name, &st);
    if (!data) return nil;
    id config = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    return [config isKindOfClass:NSDictionary.class] ? config : nil;
}

static BOOL readOptionalString(NSDictionary *config, NSString *key, NSString **value) {
    id raw = config[key];
    if (!raw || raw == NSNull.null) return YES;
    if (![raw isKindOfClass:NSString.class]) return NO;
    if ([raw length]) *value = raw;
    return YES;
}

static NSURL *openLanguage(NSURL *documents, NSURL **font, NSString **replace, NSString **failure) {
    const char *path = documents.isFileURL ? documents.fileSystemRepresentation : NULL;
    int fd = path && *path == '/' ? open(path, directoryFlags) : -1;
    if (fd < 0) {
        *failure = @"Documents is missing or is not a local directory";
        return nil;
    }
    int configFD = openat(fd, "LimbusL10n", directoryFlags);
    close(fd);
    if (configFD < 0) {
        *failure = @"missing, linked or unreadable LimbusL10n directory";
        return nil;
    }
    fd = configFD;
    NSDictionary *config = readConfig(fd);
    NSString *target = config[@"target"], *fontPath = nil, *replaceCode = nil;
    if (!config) {
        *failure = @"missing or invalid config.json";
    } else if (!isSafeComponent(target) || [target containsString:@".."]) {
        *failure = @"invalid config.json target";
    } else if (!readOptionalString(config, @"font", &fontPath) || (fontPath && !isFontPath(fontPath))) {
        *failure = @"invalid config.json font";
    } else if (!readOptionalString(config, @"replace", &replaceCode) ||
               (replaceCode && [replaceCode rangeOfString:@"\\A[A-Za-z]{2,8}(?:[-_][A-Za-z0-9]{1,8})*\\z"
                                                options:NSRegularExpressionSearch].location == NSNotFound)) {
        *failure = @"invalid config.json replace";
    }
    if (*failure) {
        close(fd);
        return nil;
    }
    NSURL *root = [documents URLByAppendingPathComponent:@"LimbusL10n" isDirectory:YES];
    for (NSString *part in @[@"LimbusCompany_Data", @"Lang", target]) {
        int child = openat(fd, part.fileSystemRepresentation, directoryFlags);
        close(fd);
        if (child < 0) {
            *failure = [@"missing, linked or unreadable language directory: " stringByAppendingString:part];
            return nil;
        }
        fd = child;
        root = [root URLByAppendingPathComponent:part isDirectory:YES];
    }
    ResourceScan scan = {.fontPath = fontPath};
    *failure = scanDirectory(fd, @"", 0, &scan);
    if (*failure) return nil;
    for (unsigned i = MainText; i <= Story; ++i) {
        if (!(scan.found & (1U << i))) {
            *failure = [@"missing required resource: " stringByAppendingString:jsonPaths[i]];
            return nil;
        }
    }
    if (fontPath && !(scan.found & (1U << Font))) {
        *failure = [@"missing configured font: " stringByAppendingString:fontPath];
        return nil;
    }
    if (font && fontPath) *font = [root URLByAppendingPathComponent:fontPath isDirectory:NO];
    if (replace) *replace = replaceCode;
    return root;
}

NSURL *LimbusL10nOpenLanguage(NSURL *documents) {
    NSString *failure = nil;
    return openLanguage(documents, NULL, NULL, &failure);
}

static const struct {
    NSString * __unsafe_unretained identifier;
    NSString * __unsafe_unretained version;
    NSString * __unsafe_unretained build;
} supportedGames[] = {
    {@"com.ProjectMoon.LimbusCompany", @"1.121.1", @"1"},
};

NSString *LimbusL10nUnsupportedGameReason(id identifier, id version, id build) {
    if (!isNonemptyString(identifier)) return @"missing or invalid CFBundleIdentifier";
    if (!isNonemptyString(version)) return @"missing or invalid CFBundleShortVersionString";
    if (!isNonemptyString(build)) return @"missing or invalid CFBundleVersion";
    for (size_t i = 0; i < sizeof supportedGames / sizeof *supportedGames; ++i) {
        if ([identifier isEqualToString:supportedGames[i].identifier] &&
            [version isEqualToString:supportedGames[i].version] &&
            [build isEqualToString:supportedGames[i].build]) return nil;
    }
    return [NSString stringWithFormat:@"unsupported game identity %@ %@ (%@)", identifier, version, build];
}

// Resolve against the already loaded framework. No code addresses or managed
// object offsets are carried over from the inspected build.
typedef void *Ref;
#define API(result, name, ...) \
    result (*name)(__VA_ARGS__) = dlsym(handle, "il2cpp_" #name); \
    if (!name) return Rejected

typedef enum { Waiting, Rejected, Active } State;
enum { StaticMember = 0x10, ManagedBoolean = 0x02, ManagedInt32 = 0x08 };

static State activate(void *handle, NSURL *root, NSURL *fontURL, NSString *replace, NSString **failure) {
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

    Ref image = assembly_get_image(game);
    if (!image) return Rejected;
    if (replace) {
        *failure = @"active game language unavailable: incompatible IL2CPP language API";
        API(bool, method_is_instance, Ref);
        API(Ref, method_get_return_type, Ref);
        API(bool, type_is_byref, Ref);
        API(int, type_get_type, Ref);
        API(bool, class_is_enum, Ref);
        API(Ref, class_enum_basetype, Ref);
        API(void, field_get_value, Ref, Ref, Ref);

        Ref global = class_from_name(image, "", "GlobalGameManager");
        Ref language = class_from_name(image, "", "LOCALIZE_LANGUAGE");
        if (!global || !language || !class_is_enum(language)) return Rejected;
        Ref base = class_enum_basetype(language);
        if (!base || type_get_type(base) != ManagedInt32) return Rejected;
        Ref getInstance = class_get_method_from_name(global, "get_Instance", 0);
        Ref getLanguage = class_get_method_from_name(global, "get_Lang", 0);
        Ref initialized = class_get_field_from_name(global, "_initByAwaken");
        if (!getInstance || method_is_instance(getInstance) || !getLanguage || !method_is_instance(getLanguage) ||
            !initialized || (field_get_flags(initialized) & StaticMember)) return Rejected;
        Ref instanceType = method_get_return_type(getInstance);
        Ref languageType = method_get_return_type(getLanguage);
        Ref initializedType = field_get_type(initialized);
        if (!instanceType || type_is_byref(instanceType) || class_from_type(instanceType) != global ||
            !languageType || type_is_byref(languageType) || class_from_type(languageType) != language ||
            !initializedType || type_is_byref(initializedType) || type_get_type(initializedType) != ManagedBoolean) {
            return Rejected;
        }

        Ref instance = runtime_invoke(getInstance, NULL, NULL, &exception);
        if (exception || (instance && object_get_class(instance) != global)) {
            *failure = @"active game language unavailable: GlobalGameManager.get_Instance failed";
            return Rejected;
        }
        bool awake = false;
        if (instance) field_get_value(instance, initialized, &awake);
        if (!awake) {
            *failure = @"active game language unavailable: GlobalGameManager.Awake did not finish";
            return Waiting;
        }

        Ref value = runtime_invoke(getLanguage, instance, NULL, &exception);
        if (exception || (value && object_get_class(value) != language)) {
            *failure = @"active game language unavailable: GlobalGameManager.get_Lang failed";
            return Rejected;
        }
        *failure = LimbusL10nReplacementFailure(replace, value ? object_unbox(value) : NULL);
        if (*failure) return Rejected;
    }

    const char *ns = "ProjectMoon.CustomLocalization";
    Ref manager = class_from_name(image, ns, "CustomLocalizeManager");
    Ref result = class_from_name(image, ns, "SearchResult");
    if (!manager || !result) return Rejected;
    Ref data = class_get_field_from_name(manager, "_data");
    Ref usingCustom = class_get_method_from_name(manager, "IsUsing", 0);
    Ref empty = class_get_method_from_name(result, "GetEmptyInited", 0);
    Ref get = class_get_method_from_name(manager, "Get", 0);
    if (!data || !(field_get_flags(data) & StaticMember) || class_from_type(field_get_type(data)) != result ||
        !usingCustom || !empty || !get) return Rejected;
    Ref inUse = runtime_invoke(usingCustom, NULL, NULL, &exception);
    if (exception || !inUse || *(bool *)object_unbox(inUse)) return Rejected;

    // Work on a boxed copy. When a font is configured, use it in both slots.
    Ref original = runtime_invoke(get, NULL, NULL, &exception);
    if (exception || !original || object_get_class(original) != result) return Rejected;
    Ref boxed = runtime_invoke(empty, NULL, NULL, &exception);
    if (exception || !boxed || object_get_class(boxed) != result) return Rejected;
    const char *names[] = {"<TitleFont>k__BackingField", "<ContextFont>k__BackingField",
                           "<CustomDirectory>k__BackingField", "<Key>k__BackingField", "_isDataExist"};
    Ref fields[5];
    for (int i = 0; i < 5; ++i) {
        fields[i] = class_get_field_from_name(result, names[i]);
        if (!fields[i] || (field_get_flags(fields[i]) & StaticMember)) return Rejected;
    }
    if (fontURL) {
        Ref load = class_get_method_from_name(manager, "TryLoadFont", 5);
        Ref path = string_new(fontURL.path.UTF8String);
        if (!load || !path) return Rejected;
        int pointSize = 78, padding = 5, atlas = 2048;
        Ref font = NULL;
        Ref args[] = {path, &pointSize, &padding, &atlas, &font};
        Ref loaded = runtime_invoke(load, NULL, args, &exception);
        if (exception || !loaded || !*(bool *)object_unbox(loaded) || !font) return Rejected;
        field_set_value(boxed, fields[0], font);
        field_set_value(boxed, fields[1], font);
    }
    Ref folder = string_new(root.path.UTF8String);
    Ref key = string_new(root.lastPathComponent.UTF8String);
    if (!folder || !key) return Rejected;
    bool exists = true;
    field_set_value(boxed, fields[2], folder);
    field_set_value(boxed, fields[3], key);
    field_set_value(boxed, fields[4], &exists);
    field_static_set_value(data, object_unbox(boxed));
    inUse = runtime_invoke(usingCustom, NULL, NULL, &exception);
    if (!exception && inUse && *(bool *)object_unbox(inUse)) return Active;
    field_static_set_value(data, object_unbox(original));
    return Rejected;
}

static void start(NSURL *root, NSURL *font, NSString *replace, unsigned attempts) {
    NSString *binary = [NSBundle.mainBundle.privateFrameworksPath
        stringByAppendingPathComponent:@"UnityFramework.framework/UnityFramework"];
    void *handle = dlopen(binary.fileSystemRepresentation, RTLD_NOLOAD | RTLD_LAZY);
    NSString *failure = replace ? @"active game language unavailable: Unity runtime cannot be queried" : nil;
    State state = handle ? activate(handle, root, font, replace, &failure) : Waiting;
    if (handle) dlclose(handle);
    if (state == Waiting && attempts) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 16 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
            start(root, font, replace, attempts - 1);
        });
    } else {
        NSLog(@"LimbusL10n: %@", state == Active ? @"language registered" : (failure ?: @"Unity localization unavailable"));
    }
}

__attribute__((constructor)) static void initializeLanguage(void) {
    @autoreleasepool {
        NSBundle *bundle = NSBundle.mainBundle;
        NSString *reason = LimbusL10nUnsupportedGameReason(
            bundle.bundleIdentifier, [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"],
            [bundle objectForInfoDictionaryKey:@"CFBundleVersion"]);
        if (reason) {
            NSLog(@"LimbusL10n: disabled: %@", reason);
            return;
        }
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSURL *documents = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                                   inDomains:NSUserDomainMask].firstObject;
            NSString *failure = nil, *replace = nil;
            NSURL *font = nil;
            NSURL *root = openLanguage(documents, &font, &replace, &failure);
            if (!root) {
                NSLog(@"LimbusL10n: resources rejected in Documents/LimbusL10n: %@", failure);
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{ start(root, font, replace, 600); });
        });
    }
}
