#import "LxUserApiModule.h"
#import "LxDerUtils.h"
#import "LxCryptoCommon.h"
#import <React/RCTBridge.h>
#import <React/RCTUtils.h>

static NSString *const kAPIActionEvent = @"api-action";

@interface LxUserApiModule ()
@property (nonatomic, strong) dispatch_queue_t jsQueue;
@property (nonatomic, strong) JSContext *jsContext;
@property (nonatomic, copy) NSString *scriptKey;
@property (nonatomic, assign) BOOL isScriptInited;
@property (nonatomic, assign) BOOL isDestroyed;
@end

@implementation LxUserApiModule

RCT_EXPORT_MODULE(UserApiModule)

- (instancetype)init {
    self = [super init];
    if (self) {
        _jsQueue = dispatch_queue_create("cn.toside.music.userapi.js", DISPATCH_QUEUE_SERIAL);
        _isDestroyed = NO;
    }
    return self;
}

- (NSArray<NSString *> *)supportedEvents {
    return @[kAPIActionEvent];
}

- (void)invalidate {
    [self destroyContextSync];
    [super invalidate];
}
#pragma mark - 事件发送

- (void)sendActionEvent:(NSString *)action data:(NSString *)data {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.bridge) return;
        [self sendEventWithName:kAPIActionEvent body:@{@"action": action, @"data": data ?: @""}];
    });
}

- (void)sendLogEvent:(NSString *)type log:(NSString *)log {
    if (log.length > 1024) log = [[log substringToIndex:1024] stringByAppendingString:@"..."];
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.bridge) return;
        [self sendEventWithName:kAPIActionEvent body:@{@"action": @"log", @"type": type, @"log": log ?: @""}];
    });
}

- (void)sendInitFailedEvent:(NSString *)errorMessage {
    NSString *data = @"{ \"info\": null, \"status\": false, \"errorMessage\": \"Create JavaScript Env Failed\" }";
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!self.bridge) return;
        [self sendEventWithName:kAPIActionEvent body:@{
            @"action": @"init",
            @"errorMessage": errorMessage ?: @"",
            @"data": data,
        }];
    });
    [self sendLogEvent:@"error" log:errorMessage ?: @""];
}

// 对齐 Android QuickJS.callNative：脚本 → 宿主动作转发
- (void)callNative:(NSString *)action data:(NSString *)data {
    if ([action isEqualToString:@"init"]) {
        if (self.isScriptInited) return;
        self.isScriptInited = YES;
    }
    [self sendActionEvent:action data:data];
}

#pragma mark - RN 接口

RCT_EXPORT_METHOD(loadScript: (NSDictionary *)data) {
    NSString *script = data[@"script"] ?: @"";
    NSString *sid = data[@"id"] ?: @"";
    NSString *name = data[@"name"] ?: @"Unknown";
    NSString *desc = data[@"description"] ?: @"";
    NSString *version = data[@"version"] ?: @"";
    NSString *author = data[@"author"] ?: @"";
    NSString *homepage = data[@"homepage"] ?: @"";
    NSString *key = [[NSUUID UUID] UUIDString];

    dispatch_async(self.jsQueue, ^{
        [self teardownContext];
        self.scriptKey = key;
        self.isScriptInited = NO;
        self.isDestroyed = NO;
        [self createJSEnv:sid name:name desc:desc version:version author:author homepage:homepage rawScript:script];
    });
}

RCT_EXPORT_METHOD(sendAction: (NSString *)action
                  info: (NSString *)info) {
    dispatch_async(self.jsQueue, ^{
        if (self.isDestroyed) return;
        [self callJSAction:action args:@[info ?: @""]];
    });
}

RCT_EXPORT_METHOD(destroy) {
    dispatch_async(self.jsQueue, ^{
        [self teardownContext];
    });
}

#pragma mark - JS 环境

// 读取 preload 脚本（Pod resource bundle → 主包回退）
- (nullable NSString *)loadPreloadScript {
    NSBundle *bundle = [NSBundle bundleForClass:[self class]];
    NSString *path = [bundle pathForResource:@"user-api-preload" ofType:@"js"];
    if (!path) path = [[NSBundle mainBundle] pathForResource:@"user-api-preload" ofType:@"js"];
    if (!path) return nil;
    NSError *error = nil;
    NSString *content = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:&error];
    return error ? nil : content;
}

- (void)teardownContext {
    self.isDestroyed = YES;
    self.jsContext = nil;
}

- (void)destroyContextSync {
    dispatch_sync(self.jsQueue, ^{
        self.isDestroyed = YES;
        self.jsContext = nil;
    });
}

- (void)createJSEnv:(NSString *)sid
               name:(NSString *)name
               desc:(NSString *)desc
            version:(NSString *)version
             author:(NSString *)author
           homepage:(NSString *)homepage
          rawScript:(NSString *)rawScript {
    NSString *preload = [self loadPreloadScript];
    if (!preload) {
        [self sendInitFailedEvent:@"create JavaScript Env failed"];
        return;
    }

    JSContext *context = [[JSContext alloc] init];
    context.name = @"lx-user-api";
    // 注意：不要自定义 exceptionHandler，否则 context.exception 不会被自动填充
    self.jsContext = context;
    [self setupEnvObjects:context];

    // 1. evaluate preload（其中会调用 lx_setup，由我们随后调用——preload 中 lx_setup 由宿主调用）
    [context evaluateScript:preload];
    [self checkException:context tag:@"preload"];

    // 2. 调用 lx_setup(key, id, name, desc, version, author, homepage, rawScript)
    JSValue *setupFn = context.globalObject[@"lx_setup"];
    if (![setupFn isUndefined]) {
        @try {
            [setupFn callWithArguments:@[self.scriptKey ?: @"", sid, name, desc, version, author, homepage, rawScript ?: @""]];
        } @catch (NSException *exception) {
            [self sendInitFailedEvent:exception.reason ?: @"lx_setup error"];
            return;
        }
        [self checkException:context tag:@"lx_setup"];
    } else {
        [self sendInitFailedEvent:@"preload lx_setup not found"];
        return;
    }

    // 3. evaluate 用户脚本
    @try {
        [context evaluateScript:rawScript ?: @""];
    } @catch (NSException *exception) {
        [self callJSAction:@"__run_error__" args:nil];
        if (!self.isScriptInited) {
            self.isScriptInited = YES;
            [self sendInitFailedEvent:exception.reason ?: @"load script error"];
        }
        return;
    }
    [self checkException:context tag:@"user script"];
}

- (void)setupEnvObjects:(JSContext *)context {
    __weak typeof(self) weakSelf = self;

    // console（JSC 默认没有 console，注入后 preload/user script 才能使用）
    [context evaluateScript:
        @";(function(){"
        @"  function fmt(args){"
        @"    var out = [];"
        @"    for (var i = 0; i < args.length; i++){"
        @"      var a = args[i];"
        @"      out.push(typeof a === 'object' && a !== null ? JSON.stringify(a) : String(a));"
        @"    }"
        @"    return out.join(' ');"
        @"  }"
        @"  globalThis.console = {"
        @"    log: function(){ __lx_native_log__('log', fmt(arguments)) },"
        @"    info: function(){ __lx_native_log__('info', fmt(arguments)) },"
        @"    warn: function(){ __lx_native_log__('warn', fmt(arguments)) },"
        @"    error: function(){ __lx_native_log__('error', fmt(arguments)) }"
        @"  }"
        @"})()"];

    context.globalObject[@"__lx_native_log__"] = ^(NSString *type, NSString *log) {
        [weakSelf sendLogEvent:type ?: @"log" log:log ?: @""];
    };

    // 脚本 → 宿主动作入口（对齐 Android __lx_native_call__，返回 undefined）
    context.globalObject[@"__lx_native_call__"] = ^(NSString *key, NSString *action, NSString *data) {
        if ([weakSelf.scriptKey isEqualToString:key]) {
            [weakSelf callNative:action ?: @"" data:data ?: @""];
        }
    };

    // utils: base64 编码（UTF-8 输入 → base64 输出）
    context.globalObject[@"__lx_native_call__utils_str2b64"] = ^(NSString *str) {
        NSData *data = [str dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
        return LxBase64Encode(data);
    };

    // utils: base64 → 字节数组 JSON 字符串（对齐 Android：Uint8Array 接收 0-255）
    context.globalObject[@"__lx_native_call__utils_b642buf"] = ^(NSString *b64) {
        NSData *data = LxBase64Decode(b64);
        NSMutableString *json = [NSMutableString stringWithString:@"["];
        const uint8_t *bytes = data.bytes;
        for (NSUInteger i = 0; i < data.length; i++) {
            [json appendFormat:@"%d", bytes[i]];
            if (i < data.length - 1) [json appendString:@","];
        }
        [json appendString:@"]"];
        return [NSString stringWithFormat:@"%@", json];
    };

    // utils: URL decode + MD5 hex（对齐 Android：先 percent-decode 再 MD5）
    context.globalObject[@"__lx_native_call__utils_str2md5"] = ^(NSString *str) {
        NSString *decoded = str ?: @"";
        // 对齐 Android URLDecoder.decode(str, "UTF-8")
        CFStringRef decodedRef = CFURLCreateStringByReplacingPercentEscapesUsingEncoding(
            NULL, (__bridge CFStringRef)str, CFSTR(""), kCFStringEncodingUTF8);
        if (decodedRef) {
            decoded = (__bridge_transfer NSString *)decodedRef;
        }
        NSData *data = [decoded dataUsingEncoding:NSUTF8StringEncoding] ?: [NSData data];
        return LxMD5Hex(data);
    };

    // utils: AES 加密（输入输出均为 base64，错误返回空串）
    context.globalObject[@"__lx_native_call__utils_aes_encrypt"] = ^(NSString *data, NSString *key, NSString *iv, NSString *mode) {
        return LxAESEncryptString(data, key, iv, mode);
    };

    // utils: RSA 加密（NoPadding 左补 0，输出 base64）
    context.globalObject[@"__lx_native_call__utils_rsa_encrypt"] = ^(NSString *data, NSString *key, NSString *padding) {
        return LxRSAEncryptString(data, key, padding ?: @"");
    };

    // setTimeout（preload 会覆盖 globalThis.setTimeout，这里提供底层 tick）
    context.globalObject[@"__lx_native_call__set_timeout"] = ^(JSValue *tid, JSValue *timeout) {
        int64_t idValue = [tid toInt32];
        double ms = [timeout toDouble];
        if (ms < 0) ms = 0;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(ms * NSEC_PER_MSEC)), dispatch_get_main_queue(), ^{
            dispatch_async(weakSelf.jsQueue, ^{
                if (weakSelf.isDestroyed) return;
                [weakSelf callJSAction:@"__set_timeout__" args:@[@(idValue)]];
            });
        });
    };
}

#pragma mark - 宿主 → 脚本

// 对齐 Android QuickJS.callJS：调用脚本全局 __lx_native__(key, action, ...args)
- (void)callJSAction:(NSString *)action args:(nullable NSArray *)args {
    JSContext *context = self.jsContext;
    if (!context || self.isDestroyed) return;
    JSValue *fn = context.globalObject[@"__lx_native__"];
    if ([fn isUndefined]) return;
    NSMutableArray *params = [NSMutableArray arrayWithObject:self.scriptKey ?: @""];
    [params addObject:action ?: @""];
    if (args) [params addObjectsFromArray:args];
    @try {
        [fn callWithArguments:params];
    } @catch (NSException *exception) {
        NSString *msg = exception.reason ?: @"unknown error";
        [self sendLogEvent:@"error" log:[NSString stringWithFormat:@"Call script error: %@", msg]];
        if (!self.isScriptInited) {
            self.isScriptInited = YES;
            [self sendInitFailedEvent:msg];
        }
        return;
    }
    [self checkException:context tag:@"__lx_native__"];
}

#pragma mark - 异常处理

- (void)checkException:(JSContext *)context tag:(NSString *)tag {
    JSValue *exception = context.exception;
    if (exception && ![exception isUndefined] && ![exception isNull]) {
        NSString *msg = [exception toString] ?: @"unknown error";
        if (msg.length > 1024) msg = [[msg substringToIndex:1024] stringByAppendingString:@"..."];
        [self sendLogEvent:@"error" log:[NSString stringWithFormat:@"[%@] %@", tag, msg]];
        if (!self.isScriptInited) {
            self.isScriptInited = YES;
            [self sendInitFailedEvent:msg];
        }
        context.exception = nil;
    }
}

@end
