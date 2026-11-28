#import "InputSourceBridge.h"
#import <Carbon/Carbon.h>

static NSString *AISStringProperty(TISInputSourceRef source, CFStringRef key) {
    CFTypeRef value = TISGetInputSourceProperty(source, key);
    if (value == NULL || CFGetTypeID(value) != CFStringGetTypeID()) {
        return nil;
    }
    return (__bridge NSString *)value;
}

static NSDictionary *AISKeyboardSourceFilter(void) {
    return @{
        (__bridge NSString *)kTISPropertyInputSourceIsEnabled: @YES,
        (__bridge NSString *)kTISPropertyInputSourceIsSelectCapable: @YES,
        (__bridge NSString *)kTISPropertyInputSourceCategory:
            (__bridge NSString *)kTISCategoryKeyboardInputSource
    };
}

NSArray<NSDictionary<NSString *, NSString *> *> *AISCopyEnabledInputSources(void) {
    NSDictionary *filter = AISKeyboardSourceFilter();
    CFArrayRef sourceList = TISCreateInputSourceList((__bridge CFDictionaryRef)filter, false);
    if (sourceList == NULL) {
        return @[];
    }

    NSMutableArray<NSDictionary<NSString *, NSString *> *> *result = [NSMutableArray array];
    CFIndex count = CFArrayGetCount(sourceList);
    for (CFIndex index = 0; index < count; index++) {
        TISInputSourceRef source = (TISInputSourceRef)CFArrayGetValueAtIndex(sourceList, index);
        NSString *identifier = AISStringProperty(source, kTISPropertyInputSourceID);
        NSString *name = AISStringProperty(source, kTISPropertyLocalizedName);
        if (identifier.length > 0) {
            [result addObject:@{
                @"id": identifier,
                @"name": name.length > 0 ? name : identifier
            }];
        }
    }
    CFRelease(sourceList);
    return [result copy];
}

NSString *AISCopyCurrentInputSourceID(void) {
    TISInputSourceRef source = TISCopyCurrentKeyboardInputSource();
    if (source == NULL) {
        return nil;
    }
    NSString *identifier = [AISStringProperty(source, kTISPropertyInputSourceID) copy];
    CFRelease(source);
    return identifier;
}

int32_t AISSelectInputSource(NSString *sourceID) {
    NSDictionary *filter = AISKeyboardSourceFilter();
    CFArrayRef sourceList = TISCreateInputSourceList((__bridge CFDictionaryRef)filter, false);
    if (sourceList == NULL) {
        return -1;
    }

    OSStatus result = -1;
    CFIndex count = CFArrayGetCount(sourceList);
    for (CFIndex index = 0; index < count; index++) {
        TISInputSourceRef source = (TISInputSourceRef)CFArrayGetValueAtIndex(sourceList, index);
        if ([AISStringProperty(source, kTISPropertyInputSourceID) isEqualToString:sourceID]) {
            result = TISSelectInputSource(source);
            break;
        }
    }
    CFRelease(sourceList);
    return (int32_t)result;
}
