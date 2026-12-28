#import "LxUtilsModule.h"
#import <React/RCTBridge.h>
#import <React/RCTUtils.h>
#import <UIKit/UIKit.h>
#import <UserNotifications/UserNotifications.h>
#import <ifaddrs.h>
#import <arpa/inet.h>
#import <sys/utsname.h>

static NSString *const kScreenStateEvent = @"screen-state";
static NSString *const kScreenSizeChangedEvent = @"screen-size-changed";

@implementation LxUtilsModule

RCT_EXPORT_MODULE(UtilsModule)

- (instancetype)init {
    self = [super init];
    if (self) {
        // 屏幕尺寸变化（横竖屏切换）→ 'screen-size-changed' 事件
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(onOrientationChange)
                                                     name:UIDeviceOrientationDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (NSArray<NSString *> *)supportedEvents {
    return @[ kScreenStateEvent, kScreenSizeChangedEvent ];
}

- (void)onOrientationChange {
    NSDictionary *size = [self currentWindowSize];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.bridge) return;
        [self sendEventWithName:kScreenSizeChangedEvent body:size];
    });
}

// 返回物理像素尺寸（JS 侧会除以 scale）
- (NSDictionary *)currentWindowSize {
    UIWindow *window = nil;
    if (@available(iOS 13.0, *)) {
        for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
            if (scene.activationState != UISceneActivationStateForegroundActive) continue;
            if (![scene isKindOfClass:[UIWindowScene class]]) continue;
            for (UIWindow *w in ((UIWindowScene *)scene).windows) {
                if (w.isKeyWindow) { window = w; break; }
            }
            if (window) break;
        }
    }
    if (!window) {
        for (UIWindow *w in UIApplication.sharedApplication.windows) {
            if (w.isKeyWindow) { window = w; break; }
        }
    }
    CGSize bounds = window ? window.bounds.size : UIScreen.mainScreen.bounds.size;
    double scale = window ? window.screen.scale : UIScreen.mainScreen.scale;
    return @{
        @"width": @(round(bounds.width * scale)),
        @"height": @(round(bounds.height * scale)),
    };
}

#pragma mark - RN 接口

RCT_EXPORT_METHOD(exitApp) {
    // iOS 不允许主动退出应用，no-op
}

RCT_EXPORT_METHOD(getSupportedAbis:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(@[ @"arm64" ]);
}

RCT_EXPORT_METHOD(installApk:(NSString *)filePath
                  fileProviderAuthority:(NSString *)fileProviderAuthority
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(@(NO));
}

RCT_EXPORT_METHOD(screenkeepAwake) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication.sharedApplication.idleTimerDisabled = YES;
    });
}

RCT_EXPORT_METHOD(screenUnkeepAwake) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIApplication.sharedApplication.idleTimerDisabled = NO;
    });
}

RCT_EXPORT_METHOD(getWIFIIPV4Address:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject) {
    NSString *address = nil;
    struct ifaddrs *interfaces = NULL;
    if (getifaddrs(&interfaces) == 0) {
        for (struct ifaddrs *ifa = interfaces; ifa != NULL; ifa = ifa->ifa_next) {
            if (!ifa->ifa_addr || ifa->ifa_addr->sa_family != AF_INET) continue;
            if (strcmp(ifa->ifa_name, "en0") != 0) continue;
            char buf[INET_ADDRSTRLEN] = {0};
            if (inet_ntop(AF_INET, &((struct sockaddr_in *)ifa->ifa_addr)->sin_addr, buf, sizeof(buf))) {
                address = [NSString stringWithUTF8String:buf];
            }
            break;
        }
        freeifaddrs(interfaces);
    }
    if (address) {
        resolve(address);
    } else {
        reject(@"-1", @"no wifi address", nil);
    }
}

RCT_EXPORT_METHOD(getDeviceName:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    struct utsname systemInfo;
    uname(&systemInfo);
    resolve([NSString stringWithUTF8String:systemInfo.machine] ?: @"Unknown");
}

RCT_EXPORT_METHOD(isNotificationsEnabled:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
    [center getNotificationSettingsWithCompletionHandler:^(UNNotificationSettings *settings) {
        resolve(@(settings.authorizationStatus == UNAuthorizationStatusAuthorized));
    }];
}

RCT_EXPORT_METHOD(openNotificationPermissionActivity:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    UNUserNotificationCenter *center = [UNUserNotificationCenter currentNotificationCenter];
    [center requestAuthorizationWithOptions:(UNAuthorizationOptionAlert | UNAuthorizationOptionSound | UNAuthorizationOptionBadge)
                          completionHandler:^(BOOL granted, NSError *error) {
        resolve(@(granted));
    }];
}

RCT_EXPORT_METHOD(shareText:(NSString *)shareTitle
                  title:(NSString *)title
                  text:(NSString *)text) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *presented = RCTPresentedViewController();
        if (!presented) return;
        UIActivityViewController *vc = [[UIActivityViewController alloc]
                                        initWithActivityItems:@[ text ?: @"" ]
                                        applicationActivities:nil];
        [presented presentViewController:vc animated:YES completion:nil];
    });
}

RCT_EXPORT_METHOD(getSystemLocales:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    NSString *locale = [NSLocale preferredLanguages].firstObject ?: @"en";
    resolve(locale);
}

RCT_EXPORT_METHOD(getWindowSize:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve([self currentWindowSize]);
}

RCT_EXPORT_METHOD(listenWindowSizeChanged) {
    // init 中已注册通知，无需额外处理
}

RCT_EXPORT_METHOD(isIgnoringBatteryOptimization:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(@(YES));
}

RCT_EXPORT_METHOD(requestIgnoreBatteryOptimization:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(@(YES));
}

@end
