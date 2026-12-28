#import <Foundation/Foundation.h>
#import <Security/Security.h>

NS_ASSUME_NONNULL_BEGIN

/// RSA 密钥 DER 编解码工具
/// Android 侧使用 X509(SPKI) 公钥 / PKCS8 私钥，iOS Security.framework 只接受 PKCS#1，
/// 这里负责两种格式之间的转换，保证与 Android 生成的密钥互通。

/// 从 X509 SubjectPublicKeyInfo (SPKI) DER 中提取 PKCS#1 RSAPublicKey
NSData *LxExtractRSAPublicKeyFromSPKI(NSData *spki);

/// 从 PKCS#8 PrivateKeyInfo DER 中提取 PKCS#1 RSAPrivateKey
NSData *LxExtractRSAPrivateKeyFromPKCS8(NSData *pkcs8);

/// 将 PKCS#1 RSAPublicKey 包装为 X509 SPKI DER
NSData *LxBuildSPKIFromRSAPublicKey(NSData *pkcs1PublicKey);

/// 将 PKCS#1 RSAPrivateKey 包装为 PKCS#8 DER
NSData *LxBuildPKCS8FromRSAPrivateKey(NSData *pkcs1PrivateKey);

/// 生成 2048 位 RSA 密钥对，返回 @{ @"publicKey": base64(SPKI), @"privateKey": base64(PKCS8) }
NSDictionary *LxGenerateRSAKeyPair(void);

/// base64 解码（宽容处理：去除所有空白字符，兼容 Android Base64.DEFAULT 的换行输出）
NSData *LxBase64Decode(NSString *base64);

/// base64 编码（无换行，等价 Android Base64.NO_WRAP）
NSString *LxBase64Encode(NSData *data);

NS_ASSUME_NONNULL_END
