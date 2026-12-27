// Scoped SpringBoard launch gating for the iOS 15.6 fixture only.
#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import <os/log.h>

static NSString *const kBundleID = @"dev.px86.encorecompatpatched";
static NSString *const kState = @"/private/var/tmp/encore-fixture-launch.plist";
static NSString *const kLog = @"/private/var/tmp/encore-fixture-launch.log";

static void note(NSString *message) {
    NSString *line = [NSString stringWithFormat:@"%ld %@\n", (long)time(NULL), message];
    NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
    int fd = open(kLog.fileSystemRepresentation, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) { write(fd, data.bytes, data.length); close(fd); }
    os_log(OS_LOG_DEFAULT, "EncoreFixtureLaunch: %{public}@", message);
}

static id get(id object, const char *name) {
    SEL s = sel_registerName(name);
    return [object respondsToSelector:s] ? ((id (*)(id, SEL))objc_msgSend)(object, s) : nil;
}

static NSString *plainPath(NSString *path) {
    return [path hasPrefix:@"/private/"] ? [path substringFromIndex:8] : path;
}

static BOOL containsBytes(const uint8_t *bytes, size_t size, const char *needle) {
    size_t n = strlen(needle);
    if (n > size) return NO;
    for (size_t i = 0; i + n <= size; i++) if (!memcmp(bytes + i, needle, n)) return YES;
    return NO;
}

// Was the fixture's program rewritten to load EncoreApps16.dylib?
static BOOL hasEncore(NSString *program) {
    int fd = open(program.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) return NO;
    uint32_t header[8] = {0};
    NSMutableData *commands = nil;
    if (pread(fd, header, 32, 0) == 32 && header[0] == 0xFEEDFACF && header[5] < (16 << 20)) {
        commands = [NSMutableData dataWithLength:header[5]];
        if (pread(fd, commands.mutableBytes, header[5], 32) != (ssize_t)header[5]) commands = nil;
    }
    close(fd);
    const uint8_t *bytes = commands.bytes;
    size_t size = commands.length;
    for (size_t at = 0, i = 0; i < header[4] && at + 8 <= size; i++) {
        uint32_t c[2];
        memcpy(c, bytes + at, 8);
        if (c[1] < 8 || c[1] > size - at) return NO;
        if (c[0] == 0xc || c[0] == 0x80000018 || c[0] == 0x1f || c[0] == 0x8000001f || c[0] == 0x23 || c[0] == 0x80000022) {
            uint32_t offset = 0;
            if (c[1] >= 12) memcpy(&offset, bytes + at + 8, 4);
            if (offset < c[1] && containsBytes(bytes + at + offset, c[1] - offset, "EncoreApps16.dylib")) return YES;
        }
        at += c[1];
    }
    return NO;
}

static BOOL fixtureReady(NSString *app) {
    if (![app containsString:@"/containers/Bundle/Application/"]) return NO;
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app stringByAppendingPathComponent:@"Info.plist"]];
    if (![info[@"CFBundleIdentifier"] isEqual:kBundleID]) return NO;
    NSString *program = info[@"CFBundleExecutable"];
    if (![program isKindOfClass:NSString.class] || !program.length) return NO;
    if (access([app stringByAppendingPathComponent:@"Frameworks/EncoreApps16.dylib"].fileSystemRepresentation, R_OK)) return NO;
    if (!hasEncore([app stringByAppendingPathComponent:program])) return NO;
    NSDictionary *state = [NSDictionary dictionaryWithContentsOfFile:kState];
    if (![state isKindOfClass:NSDictionary.class]) return NO;
    NSString *path = state[@"path"], *version = state[@"version"];
    if (![path isKindOfClass:NSString.class] || ![version isKindOfClass:NSString.class]) return NO;
    if (![plainPath(path) isEqual:plainPath(app)]) return NO;
    NSString *current = [NSString stringWithFormat:@"%@ %@", info[@"CFBundleShortVersionString"] ?: @"", info[@"CFBundleVersion"] ?: @""];
    return [version isEqual:current];
}

// The alert goes through the system's notification service, which SpringBoard itself answers: never wait for it on the main thread.
static void explain(NSString *header, NSString *message, NSString *app) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("dev.encore.fixture.launch", DISPATCH_QUEUE_SERIAL); });
    dispatch_async(queue, ^{
        static CFTypeRef shown;
        static dispatch_source_t timer;
        CFTypeRef (*create)(CFAllocatorRef, CFTimeInterval, CFOptionFlags, SInt32 *, CFDictionaryRef) = dlsym(RTLD_DEFAULT, "CFUserNotificationCreate");
        SInt32 (*cancel)(CFTypeRef) = dlsym(RTLD_DEFAULT, "CFUserNotificationCancel");
        if (!create || !cancel) return;
        void (^dismiss)(void) = ^{
            if (timer) { dispatch_source_cancel(timer); timer = nil; }
            if (shown) { cancel(shown); CFRelease(shown); shown = NULL; }
        };
        dismiss();
        NSDictionary *alert = @{@"AlertHeader": header, @"AlertMessage": message, @"DefaultButtonTitle": @"OK"};
        SInt32 error = 0;
        shown = create(NULL, 0, 0, &error, (__bridge CFDictionaryRef)alert);
        if (error) note([NSString stringWithFormat:@"alert error %d", (int)error]);
        if (!shown || !app) return;
        timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
        dispatch_source_set_timer(timer, dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), NSEC_PER_SEC, NSEC_PER_SEC / 4);
        dispatch_source_set_event_handler(timer, ^{ @autoreleasepool { if (fixtureReady(app)) dismiss(); } });
        dispatch_resume(timer);
    });
}

static BOOL held(id application) {
    NSURL *url = get(application, "bundleURL");
    if (![url isKindOfClass:NSURL.class]) return NO;
    NSString *app = url.path;
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app stringByAppendingPathComponent:@"Info.plist"]];
    if (![info[@"CFBundleIdentifier"] isEqual:kBundleID]) return NO;
    if (fixtureReady(app)) return NO;
    NSString *name = get(application, "displayName");
    if (![name isKindOfClass:NSString.class] || !name.length) name = app.lastPathComponent.stringByDeletingPathExtension;
    note([NSString stringWithFormat:@"held %@ (%@)", app, name]);
    explain([NSString stringWithFormat:@"“%@” Is Not Ready Yet", name],
            @"Encore Lite is still preparing this fixture for iOS 15.6. This usually takes a few seconds. Try again shortly.", app);
    return YES;
}

// Uses only the number of arguments and the return type, so argument type changes between iOS versions are harmless.
static IMP hookMethod(const char *clsName, const char *name, NSUInteger args, id block) {
    Class cls = objc_getClass(clsName);
    Method m = cls ? class_getInstanceMethod(cls, sel_registerName(name)) : NULL;
    if (!m) { note([NSString stringWithFormat:@"no method %s %s", clsName, name]); return NULL; }
    const char *types = method_getTypeEncoding(m) ?: "";
    NSMethodSignature *signature = [NSMethodSignature signatureWithObjCTypes:types];
    BOOL ok = signature && signature.numberOfArguments == args && signature.methodReturnType && signature.methodReturnType[0] == 'v';
    note([NSString stringWithFormat:@"hook %s %s args=%lu encoding=%s ok=%d", clsName, name,
          (unsigned long)signature.numberOfArguments, types, ok]);
    if (!ok) return NULL;
    IMP old = method_getImplementation(m);
    method_setImplementation(m, imp_implementationWithBlock(block));
    return old;
}

__attribute__((constructor)) static void start(void) {
    @autoreleasepool {
        if (NSProcessInfo.processInfo.operatingSystemVersion.majorVersion != 15) return;
        note(@"loaded");
        {
            const char *name = "activateApplication:fromIcon:location:activationSettings:actions:";
            SEL selector = sel_registerName(name);
            __block IMP old = NULL;
            id block = ^(id self, id application, id icon, uintptr_t location, id settings, id actions) {
                if (!held(application)) ((void (*)(id, SEL, id, id, uintptr_t, id, id))old)(self, selector, application, icon, location, settings, actions);
            };
            old = hookMethod("SBUIController", name, 7, block);
        }
        {
            const char *name = "systemService:handleOpenApplicationRequest:withCompletion:";
            SEL selector = sel_registerName(name);
            __block IMP old = NULL;
            id block = ^(id self, id service, id request, void (^completion)(NSError *)) {
                id identifier = get(request, "bundleIdentifier");
                if ([identifier isKindOfClass:NSString.class] && [identifier isEqual:kBundleID]) {
                    id controller = get(objc_getClass("SBApplicationController"), "sharedInstanceIfExists");
                    SEL find = sel_registerName("applicationWithBundleIdentifier:");
                    id application = controller && [controller respondsToSelector:find] ? ((id (*)(id, SEL, id))objc_msgSend)(controller, find, identifier) : nil;
                    if (!application) note(@"open request: no SBApplication");
                    else if (held(application)) { if (completion) completion(nil); return; }
                }
                ((void (*)(id, SEL, id, id, id))old)(self, selector, service, request, completion);
            };
            old = hookMethod("SBMainWorkspace", name, 5, block);
        }
    }
}
