# LX Music iOS 原生模块
# 对齐 Android 侧 cn.toside.music.mobile.* 的协议实现：
#   - UserApiModule: JavaScriptCore 复刻 QuickJS 脚本引擎（自定义音源脚本支持）
#   - CryptoModule:  AES/RSA（CommonCrypto + Security），与 Android 实现逐字节兼容
#   - CacheModule:   缓存大小/清理
#   - LyricModule:   桌面歌词 no-op stub（iOS 无悬浮窗能力）

Pod::Spec.new do |s|
  s.name         = "LxNativeModules"
  s.version      = "1.0.0"
  s.summary      = "LX Music iOS native modules"
  s.description  = "iOS native modules for lx-music-mobile (UserApi/Crypto/Cache/Lyric)"
  s.homepage     = "https://github.com/lyswhut/lx-music-mobile"
  s.license      = { :type => "Apache-2.0" }
  s.author       = { "lx-music-mobile contributors" => "lyswhut@qq.com" }
  s.platform     = :ios, "13.4"
  s.source       = { :path => __dir__ }
  s.source_files = "**/*.{h,m}"
  s.resource_bundles = { "LxNativeModules" => ["Resources/*.js"] }
  s.frameworks   = "JavaScriptCore", "Security", "CoreServices", "UserNotifications", "UIKit"
  s.dependency "React-Core"
end
