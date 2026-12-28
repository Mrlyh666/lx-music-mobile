#import "LxCryptoCommon.h"
#import "LxDerUtils.h"
#import <CommonCrypto/CommonCryptor.h>
#import <CommonCrypto/CommonDigest.h>
#import <Security/Security.h>

NS_ASSUME_NONNULL_BEGIN

static NSString *const kAESCBCPKCS7Padding = @"AES/CBC/PKCS7Padding";
static NSString *const kAESECBNoPadding = @"AES";
static NSString *const kRSAOAEP = @"RSA/ECB/OAEPWithSHA1AndMGF1Padding";
static NSString *const kRSANoPadding = @"RSA/ECB/NoPadding";

#pragma mark - AES

// 对齐 Android AES.encrypt：iv 不足 16 字节补 0
static NSString *LxAESEncrypt(NSData *data, NSData *key, NSData *iv, NSString *mode) {
    if ([mode isEqualToString:kAESECBNoPadding]) {
        return LxAESEncrypt(data, key, nil, @"AES/ECB/NoPadding");
    }
    NSData *ivData = iv ?: [NSData data];
    uint8_t finalIvs[16] = {0};
    NSUInteger ivLen = MIN(ivData.length, (NSUInteger)16);
    if (ivLen > 0) [ivData getBytes:finalIvs length:ivLen];
    NSMutableData *out = [NSMutableData dataWithLength:data.length + kCCBlockSizeAES128];
    size_t outMoved = 0;
    CCCryptorStatus status;
    if ([mode isEqualToString:kAESECBNoPadding]) {
        status = CCCrypt(kCCEncrypt, kCCAlgorithmAES128, kCCOptionECBMode,
                         key.bytes, key.length, nil,
                         data.bytes, data.length, out.mutableBytes, out.length, &outMoved);
    } else {
        status = CCCrypt(kCCEncrypt, kCCAlgorithmAES128, kCCOptionPKCS7Padding,
                         key.bytes, key.length, finalIvs,
                         data.bytes, data.length, out.mutableBytes, out.length, &outMoved);
    }
    if (status != kCCSuccess) return @"";
    out.length = outMoved;
    return LxBase64Encode(out);
}

static NSString *LxAESDecrypt(NSData *data, NSData *key, NSData *iv, NSString *mode) {
    if ([mode isEqualToString:kAESECBNoPadding]) {
        return LxAESDecrypt(data, key, nil, @"AES/ECB/NoPadding");
    }
    NSData *ivData = iv ?: [NSData data];
    uint8_t finalIvs[16] = {0};
    NSUInteger ivLen = MIN(ivData.length, (NSUInteger)16);
    if (ivLen > 0) [ivData getBytes:finalIvs length:ivLen];
    NSMutableData *out = [NSMutableData dataWithLength:data.length + kCCBlockSizeAES128];
    size_t outMoved = 0;
    CCCryptorStatus status;
    if ([mode isEqualToString:kAESECBNoPadding]) {
        status = CCCrypt(kCCDecrypt, kCCAlgorithmAES128, kCCOptionECBMode,
                         key.bytes, key.length, nil,
                         data.bytes, data.length, out.mutableBytes, out.length, &outMoved);
    } else {
        status = CCCrypt(kCCDecrypt, kCCAlgorithmAES128, kCCOptionPKCS7Padding,
                         key.bytes, key.length, finalIvs,
                         data.bytes, data.length, out.mutableBytes, out.length, &outMoved);
    }
    if (status != kCCSuccess) return @"";
    out.length = outMoved;
    return [[NSString alloc] initWithData:out encoding:NSUTF8StringEncoding] ?: @"";
}

NSString *LxAESEncryptString(NSString *dataB64, NSString *keyB64, NSString *ivB64, NSString *mode) {
    // 对齐 Android：空 iv → ECB（无 iv），否则取 iv 前 16 字节
    if (!ivB64 || ivB64.length == 0) {
        return LxAESEncrypt(LxBase64Decode(dataB64), LxBase64Decode(keyB64), nil, mode);
    }
    return LxAESEncrypt(LxBase64Decode(dataB64), LxBase64Decode(keyB64), LxBase64Decode(ivB64), mode);
}

NSString *LxAESDecryptString(NSString *dataB64, NSString *keyB64, NSString *ivB64, NSString *mode) {
    if (!ivB64 || ivB64.length == 0) {
        return LxAESDecrypt(LxBase64Decode(dataB64), LxBase64Decode(keyB64), nil, mode);
    }
    return LxAESDecrypt(LxBase64Decode(dataB64), LxBase64Decode(keyB64), LxBase64Decode(ivB64), mode);
}

#pragma mark - RSA

// 对齐 Java RSA/ECB/NoPadding：输入视为整数（左侧补 0 到模长），输出恒为模长
NSString *LxRSAEncryptString(NSString *dataB64, NSString *keyB64, NSString *padding) {
    NSData *data = LxBase64Decode(dataB64);
    NSData *keyData = LxBase64Decode(keyB64);
    if (keyData.length == 0) return @"";
    CFErrorRef error = NULL;
    NSData *pkcs1 = LxExtractRSAPublicKeyFromSPKI(keyData);
    if (!pkcs1) return @"";
    SecKeyRef key = SecKeyCreateWithData((__bridge CFDataRef)pkcs1,
                                         @{(id)kSecAttrKeyType: (id)kSecAttrKeyTypeRSA,
                                           (id)kSecAttrKeyClass: (id)kSecAttrKeyClassPublic},
                                         &error);
    if (error) { CFRelease(error); error = NULL; }
    if (!key) return @"";
    NSData *result = nil;
    if ([padding isEqualToString:kRSANoPadding]) {
        NSUInteger blockSize = SecKeyGetBlockSize(key);
        NSMutableData *padded = [NSMutableData dataWithLength:blockSize];
        NSUInteger copyLen = MIN(data.length, blockSize);
        if (copyLen > 0) [data getBytes:(uint8_t *)padded.mutableBytes + (blockSize - copyLen) length:copyLen];
        result = (__bridge_transfer NSData *)SecKeyCreateEncryptedData(key, kSecKeyAlgorithmRSAEncryptionRaw,
                                                                       (__bridge CFDataRef)padded, &error);
    } else {
        result = (__bridge_transfer NSData *)SecKeyCreateEncryptedData(key, kSecKeyAlgorithmRSAEncryptionOAEPSHA1,
                                                                       (__bridge CFDataRef)data, &error);
    }
    CFRelease(key);
    if (error) { CFRelease(error); return @""; }
    return result ? LxBase64Encode(result) : @"";
}

NSString *LxRSADecryptString(NSString *dataB64, NSString *keyB64, NSString *padding) {
    NSData *data = LxBase64Decode(dataB64);
    NSData *keyData = LxBase64Decode(keyB64);
    if (keyData.length == 0) return @"";
    CFErrorRef error = NULL;
    NSData *pkcs1 = LxExtractRSAPrivateKeyFromPKCS8(keyData);
    if (!pkcs1) return @"";
    SecKeyRef key = SecKeyCreateWithData((__bridge CFDataRef)pkcs1,
                                         @{(id)kSecAttrKeyType: (id)kSecAttrKeyTypeRSA,
                                           (id)kSecAttrKeyClass: (id)kSecAttrKeyClassPrivate},
                                         &error);
    if (error) { CFRelease(error); error = NULL; }
    if (!key) return @"";
    NSData *result = nil;
    if ([padding isEqualToString:kRSANoPadding]) {
        result = (__bridge_transfer NSData *)SecKeyCreateDecryptedData(key, kSecKeyAlgorithmRSAEncryptionRaw,
                                                                       (__bridge CFDataRef)data, &error);
    } else {
        result = (__bridge_transfer NSData *)SecKeyCreateDecryptedData(key, kSecKeyAlgorithmRSAEncryptionOAEPSHA1,
                                                                       (__bridge CFDataRef)data, &error);
    }
    CFRelease(key);
    if (error) { CFRelease(error); return @""; }
    if (!result) return @"";
    return [[NSString alloc] initWithData:result encoding:NSUTF8StringEncoding] ?: @"";
}

#pragma mark - MD5

NSString *LxMD5Hex(NSData *data) {
    uint8_t digest[CC_MD5_DIGEST_LENGTH];
    CC_MD5(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_MD5_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_MD5_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    return hex;
}

NS_ASSUME_NONNULL_END
