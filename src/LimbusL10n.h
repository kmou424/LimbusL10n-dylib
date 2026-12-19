#import <Foundation/Foundation.h>

// Returns the configured language directory after structural validation of local resources.
// The caller must keep the directory unchanged for the lifetime of the process.
FOUNDATION_EXPORT NSURL * _Nullable LimbusL10nOpenLanguage(NSURL * _Nullable documents);

// Returns nil for an explicitly supported bundle identifier, version and build.
// Accepts raw Info.plist values so missing fields and incorrect types can be diagnosed.
FOUNDATION_EXPORT NSString * _Nullable LimbusL10nUnsupportedGameReason(
    id _Nullable identifier, id _Nullable version, id _Nullable build);
