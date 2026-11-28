#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSArray<NSDictionary<NSString *, NSString *> *> *AISCopyEnabledInputSources(void);
FOUNDATION_EXPORT NSString * _Nullable AISCopyCurrentInputSourceID(void);
FOUNDATION_EXPORT int32_t AISSelectInputSource(NSString *sourceID);

NS_ASSUME_NONNULL_END
