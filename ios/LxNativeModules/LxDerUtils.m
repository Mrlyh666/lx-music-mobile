#import "LxDerUtils.h"
#import <CommonCrypto/CommonDigest.h>

NS_ASSUME_NONNULL_BEGIN

#pragma mark - DER 解析

typedef struct {
    const uint8_t *content;   // 内容起始
    NSUInteger contentLength; // 内容长度
    const uint8_t *next;      // 下一个 TLV 起始
    NSUInteger nextLength;    // 剩余长度
    uint8_t tag;
} LxDERTLV;

// 解析一个 TLV（tag + length + value），失败返回 NO
static BOOL LxDERParseTLV(const uint8_t *buf, NSUInteger len, LxDERTLV *out) {
    if (len < 2) return NO;
    out->tag = buf[0];
    const uint8_t *p = buf + 1;
    NSUInteger remaining = len - 1;
    uint64_t contentLength = 0;
    if (*p & 0x80) {
        // 长格式
        uint8_t numBytes = *p & 0x7F;
        if (numBytes == 0 || numBytes > 4) return NO;
        p++;
        remaining--;
        if (remaining < numBytes) return NO;
        for (uint8_t i = 0; i < numBytes; i++) {
            contentLength = (contentLength << 8) | p[i];
        }
        p += numBytes;
        remaining -= numBytes;
    } else {
        contentLength = *p;
        p++;
        remaining--;
    }
    if (contentLength > remaining) return NO;
    out->content = p;
    out->contentLength = (NSUInteger)contentLength;
    out->next = p + contentLength;
    out->nextLength = remaining - (NSUInteger)contentLength;
    return YES;
}

// 跳过 n 个 TLV
static BOOL LxDERSkip(const uint8_t *buf, NSUInteger len, NSUInteger count, const uint8_t **outBuf, NSUInteger *outLen) {
    const uint8_t *p = buf;
    NSUInteger l = len;
    for (NSUInteger i = 0; i < count; i++) {
        LxDERTLV tlv;
        if (!LxDERParseTLV(p, l, &tlv)) return NO;
        p = tlv.next;
        l = tlv.nextLength;
    }
    *outBuf = p;
    *outLen = l;
    return YES;
}

#pragma mark - DER 构建

// 构建一个 TLV
static NSData *LxDERBuildTLV(uint8_t tag, NSData *content) {
    NSUInteger contentLength = content.length;
    NSMutableData *out = [NSMutableData dataWithCapacity:contentLength + 8];
    uint8_t tagByte = tag;
    [out appendBytes:&tagByte length:1];
    if (contentLength < 0x80) {
        uint8_t lenByte = (uint8_t)contentLength;
        [out appendBytes:&lenByte length:1];
    } else if (contentLength <= 0xFF) {
        uint8_t lenBytes[2] = {0x81, (uint8_t)contentLength};
        [out appendBytes:lenBytes length:2];
    } else if (contentLength <= 0xFFFF) {
        uint8_t lenBytes[3] = {0x82, (uint8_t)(contentLength >> 8), (uint8_t)(contentLength & 0xFF)};
        [out appendBytes:lenBytes length:3];
    } else {
        uint8_t lenBytes[4] = {0x83, (uint8_t)(contentLength >> 16), (uint8_t)((contentLength >> 8) & 0xFF), (uint8_t)(contentLength & 0xFF)};
        [out appendBytes:lenBytes length:4];
    }
    [out appendData:content];
    return out;
}

// rsaEncryption OID: 1.2.840.113549.1.1.1 → 06 09 2A 86 48 86 F7 0D 01 01 01
static NSData *LxDERRSAEncryptionOID(void) {
    static uint8_t oid[] = {0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01};
    return [NSData dataWithBytes:oid length:sizeof(oid)];
}

static NSData *LxDERNull(void) {
    static uint8_t null[] = {0x05, 0x00};
    return [NSData dataWithBytes:null length:sizeof(null)];
}

#pragma mark - 公开实现

NSData *LxExtractRSAPublicKeyFromSPKI(NSData *spki) {
    const uint8_t *bytes = spki.bytes;
    NSUInteger len = spki.length;
    // SEQUENCE { SEQUENCE {OID, NULL}, BITSTRING { 0x00, RSAPublicKey } }
    LxDERTLV outer;
    if (!LxDERParseTLV(bytes, len, &outer)) return nil;
    if (outer.tag != 0x30) return nil;
    // 第一个 TLV：算法标识（跳过）
    const uint8_t *p;
    NSUInteger l;
    if (!LxDERSkip(outer.content, outer.contentLength, 1, &p, &l)) return nil;
    // 第二个 TLV：BIT STRING
    LxDERTLV bitString;
    if (!LxDERParseTLV(p, l, &bitString)) return nil;
    if (bitString.tag != 0x03) return nil;
    if (bitString.contentLength < 1) return nil;
    // 第一个字节是 unused bits（0x00），剩余为 PKCS#1
    return [NSData dataWithBytes:bitString.content + 1 length:bitString.contentLength - 1];
}

NSData *LxExtractRSAPrivateKeyFromPKCS8(NSData *pkcs8) {
    const uint8_t *bytes = pkcs8.bytes;
    NSUInteger len = pkcs8.length;
    // SEQUENCE { INTEGER 0, SEQUENCE {OID, NULL}, OCTETSTRING { PKCS#1 } }
    LxDERTLV outer;
    if (!LxDERParseTLV(bytes, len, &outer)) return nil;
    if (outer.tag != 0x30) return nil;
    const uint8_t *p;
    NSUInteger l;
    // 跳过 version(INTEGER) 和 algorithm(SEQUENCE)
    if (!LxDERSkip(outer.content, outer.contentLength, 2, &p, &l)) return nil;
    LxDERTLV octetString;
    if (!LxDERParseTLV(p, l, &octetString)) return nil;
    if (octetString.tag != 0x04) return nil;
    return [NSData dataWithBytes:octetString.content length:octetString.contentLength];
}

NSData *LxBuildSPKIFromRSAPublicKey(NSData *pkcs1PublicKey) {
    // BIT STRING: 0x00 unused bits + key
    NSMutableData *bitStringContent = [NSMutableData data];
    uint8_t unusedBits = 0x00;
    [bitStringContent appendBytes:&unusedBits length:1];
    [bitStringContent appendData:pkcs1PublicKey];
    NSData *bitString = LxDERBuildTLV(0x03, bitStringContent);
    // AlgorithmIdentifier: SEQUENCE { OID, NULL }
    NSMutableData *algContent = [NSMutableData data];
    [algContent appendData:LxDERRSAEncryptionOID()];
    [algContent appendData:LxDERNull()];
    NSData *alg = LxDERBuildTLV(0x30, algContent);
    // SPKI: SEQUENCE { alg, bitString }
    NSMutableData *spkiContent = [NSMutableData data];
    [spkiContent appendData:alg];
    [spkiContent appendData:bitString];
    return LxDERBuildTLV(0x30, spkiContent);
}

NSData *LxBuildPKCS8FromRSAPrivateKey(NSData *pkcs1PrivateKey) {
    // version: INTEGER 0
    static uint8_t version[] = {0x02, 0x01, 0x00};
    NSData *versionData = [NSData dataWithBytes:version length:sizeof(version)];
    // AlgorithmIdentifier
    NSMutableData *algContent = [NSMutableData data];
    [algContent appendData:LxDERRSAEncryptionOID()];
    [algContent appendData:LxDERNull()];
    NSData *alg = LxDERBuildTLV(0x30, algContent);
    // OCTET STRING { pkcs1 }
    NSData *octetString = LxDERBuildTLV(0x04, pkcs1PrivateKey);
    // PKCS8: SEQUENCE { version, alg, octetString }
    NSMutableData *pkcs8Content = [NSMutableData data];
    [pkcs8Content appendData:versionData];
    [pkcs8Content appendData:alg];
    [pkcs8Content appendData:octetString];
    return LxDERBuildTLV(0x30, pkcs8Content);
}

NSDictionary *LxGenerateRSAKeyPair(void) {
    NSDictionary *attributes = @{
        (id)kSecAttrKeyType: (id)kSecAttrKeyTypeRSA,
        (id)kSecAttrKeySizeInBits: @2048,
    };
    CFErrorRef error = NULL;
    SecKeyRef privateKey = SecKeyCreateRandomKey((__bridge CFDictionaryRef)attributes, &error);
    if (error) {
        CFRelease(error);
        return nil;
    }
    if (!privateKey) return nil;
    SecKeyRef publicKey = SecKeyCopyPublicKey(privateKey);

    NSData *pkcs1Public = (__bridge_transfer NSData *)SecKeyCopyExternalRepresentation(publicKey, &error);
    NSData *pkcs1Private = (__bridge_transfer NSData *)SecKeyCopyExternalRepresentation(privateKey, &error);
    CFRelease(privateKey);
    if (publicKey) CFRelease(publicKey);
    if (error) {
        CFRelease(error);
        return nil;
    }

    NSData *spki = LxBuildSPKIFromRSAPublicKey(pkcs1Public);
    NSData *pkcs8 = LxBuildPKCS8FromRSAPrivateKey(pkcs1Private);
    return @{
        @"publicKey": LxBase64Encode(spki),
        @"privateKey": LxBase64Encode(pkcs8),
    };
}

NSData *LxBase64Decode(NSString *base64) {
    if (!base64) return [NSData data];
    // 去除所有空白（兼容 Android Base64.DEFAULT 的换行输出）
    NSMutableString *clean = [base64 mutableCopy];
    [clean replaceOccurrencesOfString:@"\n" withString:@"" options:0 range:NSMakeRange(0, clean.length)];
    [clean replaceOccurrencesOfString:@"\r" withString:@"" options:0 range:NSMakeRange(0, clean.length)];
    [clean replaceOccurrencesOfString:@" " withString:@"" options:0 range:NSMakeRange(0, clean.length)];
    [clean replaceOccurrencesOfString:@"\t" withString:@"" options:0 range:NSMakeRange(0, clean.length)];
    return [[NSData alloc] initWithBase64EncodedString:clean options:0] ?: [NSData data];
}

NSString *LxBase64Encode(NSData *data) {
    return [data base64EncodedStringWithOptions:0] ?: @"";
}

NS_ASSUME_NONNULL_END
