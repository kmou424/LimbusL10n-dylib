#import <Foundation/Foundation.h>

// Returns the configured language directory after structural validation of local resources.
// The caller must keep the directory unchanged for the lifetime of the process.
FOUNDATION_EXPORT NSURL * _Nullable LimbusL10nOpenLanguage(NSURL * _Nullable documents);

// Returns nil only for the exact Limbus Company bundle identifier.
// Accepts the raw Info.plist value to diagnose missing or invalid identifiers.
FOUNDATION_EXPORT NSString * _Nullable LimbusL10nUnsupportedGameReason(id _Nullable identifier);

// Returns nil for the verified version and build, or a diagnostic for best-effort loading.
FOUNDATION_EXPORT NSString * _Nullable LimbusL10nUntestedGameWarning(id _Nullable version, id _Nullable build);
