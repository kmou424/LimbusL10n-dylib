#import <Foundation/Foundation.h>

// Returns the original LLC_zh-CN directory only for the supported resource pair.
// The caller must keep the directory unchanged for the lifetime of the process.
FOUNDATION_EXPORT NSURL * _Nullable LimbusCNOpenLanguage(NSURL * _Nonnull documents);
