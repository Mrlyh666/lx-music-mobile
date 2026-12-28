#import "LxCryptoModule.h"
#import "LxCryptoCommon.h"
#import "LxDerUtils.h"
#import <React/RCTBridge.h>
#import <React/RCTUtils.h>

@implementation LxCryptoModule

RCT_EXPORT_MODULE(CryptoModule)

RCT_EXPORT_METHOD(generateRsaKey:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject) {
    NSDictionary *keys = LxGenerateRSAKeyPair();
    if (keys == nil) {
        reject(@"-1", @"generate RSA key pair failed", nil);
        return;
    }
    resolve(keys);
}

RCT_EXPORT_METHOD(rsaEncrypt:(NSString *)text
                  key:(NSString *)key
                  padding:(NSString *)padding
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(LxRSAEncryptString(text, key, padding));
}

RCT_EXPORT_METHOD(rsaDecrypt:(NSString *)text
                  key:(NSString *)key
                  padding:(NSString *)padding
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(LxRSADecryptString(text, key, padding));
}

RCT_EXPORT_SYNCHRONOUS_TYPED_METHOD(NSString *, rsaEncryptSync:(NSString *)text
                  key:(NSString *)key
                  padding:(NSString *)padding) {
    return LxRSAEncryptString(text, key, padding);
}

RCT_EXPORT_SYNCHRONOUS_TYPED_METHOD(NSString *, rsaDecryptSync:(NSString *)text
                  key:(NSString *)key
                  padding:(NSString *)padding) {
    return LxRSADecryptString(text, key, padding);
}

RCT_EXPORT_METHOD(aesEncrypt:(NSString *)text
                  key:(NSString *)key
                  iv:(NSString *)iv
                  mode:(NSString *)mode
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(LxAESEncryptString(text, key, iv, mode));
}

RCT_EXPORT_METHOD(aesDecrypt:(NSString *)text
                  key:(NSString *)key
                  iv:(NSString *)iv
                  mode:(NSString *)mode
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(__unused RCTPromiseRejectBlock)reject) {
    resolve(LxAESDecryptString(text, key, iv, mode));
}

RCT_EXPORT_SYNCHRONOUS_TYPED_METHOD(NSString *, aesEncryptSync:(NSString *)text
                  key:(NSString *)key
                  iv:(NSString *)iv
                  mode:(NSString *)mode) {
    return LxAESEncryptString(text, key, iv, mode);
}

RCT_EXPORT_SYNCHRONOUS_TYPED_METHOD(NSString *, aesDecryptSync:(NSString *)text
                  key:(NSString *)key
                  iv:(NSString *)iv
                  mode:(NSString *)mode) {
    return LxAESDecryptString(text, key, iv, mode);
}

RCT_EXPORT_METHOD(sha1:(NSString *)input
                  resolve:(RCTPromiseResolveBlock)resolve
                  reject:(RCTPromiseRejectBlock)reject) {
    NSData *data = [input dataUsingEncoding:NSUTF8StringEncoding];
    if (!data) {
        reject(@"SHA1_ERROR", @"哈希计算失败", nil);
        return;
    }
    uint8_t digest[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA1_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    resolve(hex);
}

@end
