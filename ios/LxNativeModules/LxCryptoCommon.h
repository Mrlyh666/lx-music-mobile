#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// 共享加密工具（CryptoModule 与 UserApiModule 脚本环境共用）
/// 行为逐字节对齐 Android cn.toside.music.mobile.crypto.{AES,RSA}

// AES：输入输出均为 base64；iv 为空串时走 ECB NoPadding；错误返回空串
NSString *LxAESEncryptString(NSString *dataB64, NSString *keyB64, NSString *ivB64, NSString *mode);
NSString *LxAESDecryptString(NSString *dataB64, NSString *keyB64, NSString *ivB64, NSString *mode);

// RSA：输入 base64，输出 base64；NoPadding 左补 0 到模长；错误返回空串
NSString *LxRSAEncryptString(NSString *dataB64, NSString *keyB64, NSString *padding);
NSString *LxRSADecryptString(NSString *dataB64, NSString *keyB64, NSString *padding);

// MD5 hex（UTF-8 输入）
NSString *LxMD5Hex(NSData *data);

NS_ASSUME_NONNULL_END
