#import <Foundation/Foundation.h>
#import <stdint.h>

static inline NSString *LimbusL10nReplacementFailure(NSString *replace, const int32_t *language) {
    if (!replace.length) return nil;
    if (!language) return @"active game language unavailable: get_Lang returned no value";

    // Assembly-CSharp.LOCALIZE_LANGUAGE (1.121.1 build 1). NONE is not a built-in language.
    static NSString *const codes[] = {@"KR", @"EN", @"JP"};
    if ((uint32_t)*language >= sizeof codes / sizeof *codes) {
        return [NSString stringWithFormat:@"active game language unavailable: unexpected LOCALIZE_LANGUAGE %d", *language];
    }
    NSString *code = codes[*language];
    if ([code caseInsensitiveCompare:replace] == NSOrderedSame) return nil;
    return [NSString stringWithFormat:@"active game language %@ does not match replace=%@", code, replace];
}
