#import <React/RCTEventEmitter.h>
#import <JavaScriptCore/JavaScriptCore.h>

NS_ASSUME_NONNULL_BEGIN

/// 对齐 Android cn.toside.music.mobile.userApi.UserApiModule + QuickJS
/// 在独立 JS 队列中运行自定义音源脚本（user-api-preload.js + 用户脚本），
/// 通过 'api-action' 事件与 RN JS 层双向传递 JSON。
@interface LxUserApiModule : RCTEventEmitter

@end

NS_ASSUME_NONNULL_END
