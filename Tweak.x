// Tweak.x — 汽水音乐 (Luna / com.soda.music) 激励视频跳过
// 不依赖 CydiaSubstrate，只用 objc runtime API

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

static void qs_log(NSString *fmt, ...) {
    va_list a; va_start(a, fmt);
    NSString *s = [[NSString alloc] initWithFormat:fmt arguments:a];
    va_end(a);
    NSLog(@"[QSAdSkip] %@", s);

    static dispatch_queue_t q; static dispatch_once_t once;
    dispatch_once(&once, ^{ q = dispatch_queue_create("qishuiadskip.log", NULL); });
    dispatch_async(q, ^{
        NSString *path = @"/var/mobile/QSAdSkip.log";
        NSString *line = [NSString stringWithFormat:@"%@  %@\n", [NSDate date], s];
        NSFileManager *fm = [NSFileManager defaultManager];
        if (![fm fileExistsAtPath:path]) {
            [line writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
            return;
        }
        NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
        if (!fh) return;
        @try {
            [fh seekToEndOfFile];
            [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
        } @catch (NSException *e) {}
        [fh closeFile];
    });
}

static id qs_get(id obj, const char *selName) {
    SEL s = sel_registerName(selName);
    if (![obj respondsToSelector:s]) return nil;
    @try { return ((id (*)(id, SEL))objc_msgSend)(obj, s); } @catch (NSException *e) { return nil; }
}

static void qs_fire_reward(id delegate, id ad) {
    if (!delegate) { qs_log(@"no delegate"); return; }

    SEL s1 = sel_registerName("videoAdBecomeEffective:");
    if ([delegate respondsToSelector:s1]) {
        @try {
            ((void (*)(id, SEL, id))objc_msgSend)(delegate, s1, ad ?: delegate);
            qs_log(@"FIRE videoAdBecomeEffective:");
        } @catch (NSException *e) { qs_log(@"fire1 threw %@", e); }
    }

    SEL s2 = sel_registerName("luckyRewardedVideoAdBecomeEffective:callback:");
    if ([delegate respondsToSelector:s2]) {
        @try {
            ((void (*)(id, SEL, id, id))objc_msgSend)(delegate, s2, ad ?: delegate, nil);
            qs_log(@"FIRE luckyRewardedVideoAdBecomeEffective:callback:");
        } @catch (NSException *e) { qs_log(@"fire2 threw %@", e); }
    }
}

typedef void (*QSShowIMP)(id, SEL);

static QSShowIMP orig_show_base = NULL;
static QSShowIMP orig_show_ctrl = NULL;

static void qs_handle_show(id self) {
    id delegate = qs_get(self, "delegate");
    if (!delegate) delegate = qs_get(self, "adRewardedVideoController");
    if (!delegate) delegate = qs_get(self, "manager");

    qs_log(@"bdarShow %@ delegate=%@", [self class], [delegate class]);

    __weak id weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(400 * NSEC_PER_MSEC)),
                   dispatch_get_main_queue(), ^{
        qs_fire_reward(delegate, weakSelf);
        id vc = qs_get(weakSelf, "backVC");
        if ([vc isKindOfClass:[UIViewController class]]) {
            @try { [vc dismissViewControllerAnimated:NO completion:nil]; } @catch (NSException *e) {}
        }
    });
}

static void my_show_base(id self, SEL _cmd) {
    if (orig_show_base) orig_show_base(self, _cmd);
    qs_handle_show(self);
}

static void my_show_ctrl(id self, SEL _cmd) {
    if (orig_show_ctrl) orig_show_ctrl(self, _cmd);
    qs_handle_show(self);
}

// 纯 runtime 替换实现，不依赖 CydiaSubstrate
static BOOL qs_install(const char *clsName, const char *selName, IMP repl, IMP *origOut) {
    Class cls = objc_getClass(clsName);
    if (!cls) { qs_log(@"class missing: %s", clsName); return NO; }
    SEL sel = sel_registerName(selName);
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) { qs_log(@"method missing: %s %s", clsName, selName); return NO; }

    IMP prev = method_setImplementation(m, repl);
    if (origOut) *origOut = prev;
    qs_log(@"hooked %s %s", clsName, selName);
    return YES;
}

__attribute__((constructor))
static void qs_init(void) {
    qs_log(@"loaded pid=%d", getpid());

    qs_install("BDARewardedVideoAdBaseController", "bdarShow",
               (IMP)my_show_base, (IMP *)&orig_show_base);
    qs_install("BDARewardedVideoAdController", "bdarShow",
               (IMP)my_show_ctrl, (IMP *)&orig_show_ctrl);

    qs_log(@"init done");
}
