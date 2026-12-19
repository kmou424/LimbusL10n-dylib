#import <Foundation/Foundation.h>

// Returns a diagnostic when a configured replacement cannot use the saved language.
FOUNDATION_EXPORT NSString * _Nullable LimbusL10nReplacementFailure(NSString * _Nullable replace,
                                                                   NSString * _Nullable saved);
