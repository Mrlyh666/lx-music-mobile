#import "LxCacheModule.h"
#import <React/RCTBridge.h>

@implementation LxCacheModule

RCT_EXPORT_MODULE(CacheModule)

// 递归统计目录大小
static unsigned long long LxDirectorySize(NSString *path) {
    NSFileManager *fm = [NSFileManager defaultManager];
    BOOL isDir = NO;
    if (![fm fileExistsAtPath:path isDirectory:&isDir] || !isDir) return 0;
    unsigned long long total = 0;
    NSError *error = nil;
    NSArray<NSString *> *children = [fm contentsOfDirectoryAtPath:path error:&error];
    for (NSString *child in children) {
        NSString *childPath = [path stringByAppendingPathComponent:child];
        NSDictionary *attrs = [fm attributesOfItemAtPath:childPath error:nil];
        if (attrs) {
            NSString *fileType = attrs[NSFileType];
            if ([fileType isEqualToString:NSFileTypeDirectory]) {
                total += LxDirectorySize(childPath);
            } else {
                total += [attrs[NSFileSize] unsignedLongLongValue];
            }
        }
    }
    return total;
}

RCT_EXPORT_METHOD(getAppCacheSize:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    NSString *cachePath = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject] ?: @"";
    double size = (double)LxDirectorySize(cachePath);
    resolve(@(size));
}

RCT_EXPORT_METHOD(clearAppCache:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *cachePath = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES) firstObject];
    if (!cachePath) {
        reject(@"-1", @"cache directory not found", nil);
        return;
    }
    NSError *error = nil;
    NSArray<NSString *> *children = [fm contentsOfDirectoryAtPath:cachePath error:&error];
    if (error) {
        reject(@"-1", error.localizedDescription ?: @"clear cache failed", error);
        return;
    }
    for (NSString *child in children) {
        NSString *childPath = [cachePath stringByAppendingPathComponent:child];
        NSError *removeError = nil;
        [fm removeItemAtPath:childPath error:&removeError];
    }
    resolve(nil);
}

@end
