#import <React/RCTBridgeModule.h>
#import <React/RCTEventEmitter.h>

NS_ASSUME_NONNULL_BEGIN

/// iOS 无悬浮窗能力，桌面歌词为 no-op stub
/// 方法面与 Android cn.toside.music.mobile.lyric.LyricModule 一致，调用不产生任何效果
@interface LxLyricModule : RCTEventEmitter

@end

NS_ASSUME_NONNULL_END
