// Scoped fixture installer/patcher: only touches dev.px86.encorecompatpatched.
#import <Foundation/Foundation.h>
#include <spawn.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>
#include <fstream>
#include <set>
#include <sstream>
#include "../patcher/rewrite.h"

extern char **environ;
static NSString *const kBundleID = @"dev.px86.encorecompatpatched";
static NSString *const kEmbed = @"@loader_path/Frameworks/EncoreApps16.dylib";
static NSString *const kApps = @"/var/containers/Bundle/Application";
static NSString *const kState = @"/var/jb/var/lib/encore-lite";
static NSString *const kData = @"/var/jb/usr/share/encore-lite";
static NSString *const kLibrary = @"/var/jb/usr/lib/encore-lite/EncoreApps16.dylib";
static NSString *const kLdid = @"/usr/bin/ldid";

static Bytes readFile(NSString *path) {
    NSData *d = [NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil];
    if (!d) throw std::runtime_error(std::string("cannot read ") + path.UTF8String);
    const uint8_t *p = (const uint8_t *)d.bytes;
    return Bytes(p, p + d.length);
}
static void writeFile(NSString *path, const void *bytes, size_t size, mode_t mode = 0644) {
    NSString *tmp = [path stringByAppendingString:@".encore-new"];
    int fd = open(tmp.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, mode);
    if (fd < 0) throw std::runtime_error(std::string("cannot write ") + path.UTF8String);
    bool ok = true;
    for (size_t done = 0; ok && done < size;) {
        ssize_t n = write(fd, (const char *)bytes + done, size - done);
        if (n <= 0) ok = false; else done += (size_t)n;
    }
    ok = !close(fd) && ok && !chmod(tmp.fileSystemRepresentation, mode);
    if (!ok || rename(tmp.fileSystemRepresentation, path.fileSystemRepresentation))
        throw std::runtime_error(std::string("cannot write ") + path.UTF8String);
}
static NSString *executableOf(NSString *app) {
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app stringByAppendingPathComponent:@"Info.plist"]];
    NSString *name = info[@"CFBundleExecutable"];
    return [name isKindOfClass:NSString.class] && name.length ? [app stringByAppendingPathComponent:name] : nil;
}
static BOOL isPatched(NSString *path) {
    try {
        Bytes d = readFile(path);
        if (!encore_is_macho(d)) return NO;
        uint32_t n = 0; memcpy(&n, d.data() + 16, 4); uint64_t at = 32;
        for (uint32_t i = 0; i < n; i++) {
            uint32_t cmd = 0, size = 0; memcpy(&cmd, d.data() + at, 4); memcpy(&size, d.data() + at + 4, 4);
            if (size < 8) return NO;
            if (cmd == 0xC || cmd == 0x80000018) {
                uint32_t off = 0; memcpy(&off, d.data() + at + 8, 4);
                std::string p((const char *)d.data() + at + off, size - off);
                p = p.substr(0, p.find('\0'));
                if (p.find("EncoreApps16.dylib") != std::string::npos) return YES;
            }
            at += size;
        }
    } catch (...) {}
    return NO;
}
static NSString *fixtureApp(NSString **bundleOut = nil) {
    NSFileManager *fm = NSFileManager.defaultManager;
    for (NSString *uuid in [fm contentsOfDirectoryAtPath:kApps error:nil]) {
        NSString *folder = [kApps stringByAppendingPathComponent:uuid];
        for (NSString *name in [fm contentsOfDirectoryAtPath:folder error:nil]) {
            if (![name.pathExtension isEqual:@"app"]) continue;
            NSString *app = [folder stringByAppendingPathComponent:name];
            NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app stringByAppendingPathComponent:@"Info.plist"]];
            if (![info[@"CFBundleIdentifier"] isEqual:kBundleID]) continue;
            if (bundleOut) *bundleOut = info[@"CFBundleIdentifier"];
            return app;
        }
    }
    return nil;
}
static NSString *recordDir() { return [kState stringByAppendingPathComponent:[@"apps/" stringByAppendingString:kBundleID]]; }
static void ensureDir(NSString *path) {
    if (![NSFileManager.defaultManager createDirectoryAtPath:path withIntermediateDirectories:YES attributes:nil error:nil])
        throw std::runtime_error(std::string("cannot create ") + path.UTF8String);
}
static std::unordered_set<std::string> lines(NSString *path) {
    std::unordered_set<std::string> out; std::ifstream in(path.UTF8String); std::string line;
    if (!in) throw std::runtime_error(std::string("missing ") + path.UTF8String);
    while (std::getline(in, line)) if (!line.empty()) out.insert(line);
    return out;
}
static void lowerMinos(Bytes &data) {
    if (data.size() < 32) return;
    uint32_t n = 0; memcpy(&n, data.data() + 16, 4); uint64_t at = 32;
    for (uint32_t i = 0; i < n; i++) {
        uint32_t cmd = 0, size = 0; memcpy(&cmd, data.data() + at, 4); memcpy(&size, data.data() + at + 4, 4);
        if (size < 8) return;
        if (cmd == 0x32 && at + 16 <= data.size()) {
            uint32_t platform = 0; memcpy(&platform, data.data() + at + 8, 4);
            if (platform == 2) { uint32_t v = 0x0f0600; memcpy(data.data() + at + 12, &v, 4); }
        }
        at += size;
    }
}
static NSData *entitlementsOf(const Bytes &d) {
    NSMutableDictionary *merged = [NSMutableDictionary dictionary];
    auto u32 = [&](size_t at) -> uint32_t { if (at + 4 > d.size()) return 0; uint32_t v; memcpy(&v, d.data() + at, 4); return v; };
    size_t at = 32, signature = 0;
    for (uint32_t i = 0, n = u32(16); i < n && u32(at + 4) >= 8; i++, at += u32(at + 4)) if (u32(at) == 0x1d) signature = u32(at + 8);
    if (signature && ntohl(u32(signature)) == 0xfade0cc0) {
        for (uint32_t i = 0, n = ntohl(u32(signature + 8)); i < n && i < 64; i++) {
            size_t blob = signature + ntohl(u32(signature + 16 + i * 8)); uint32_t size = ntohl(u32(blob + 4));
            if (size < 44 || blob + size > d.size() || ntohl(u32(blob)) != 0xfade7171) continue;
            id plist = [NSPropertyListSerialization propertyListWithData:[NSData dataWithBytes:d.data() + blob + 8 length:size - 8] options:0 format:nil error:nil];
            if ([plist isKindOfClass:NSDictionary.class]) [merged addEntriesFromDictionary:plist];
        }
    }
    [merged removeObjectForKey:@"com.apple.private.security.no-container"];
    for (NSString *k in @[@"platform-application", @"get-task-allow", @"run-unsigned-code", @"com.apple.private.skip-library-validation"]) merged[k] = @YES;
    return [NSPropertyListSerialization dataWithPropertyList:merged format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
}
static int run(NSArray<NSString *> *args) {
    std::vector<char *> argv; for (NSString *a in args) argv.push_back((char *)a.fileSystemRepresentation); argv.push_back(nullptr);
    pid_t pid; int status = 0;
    if (posix_spawn(&pid, argv[0], nullptr, nullptr, argv.data(), environ)) return 127;
    while (waitpid(pid, &status, 0) < 0 && errno == EINTR) {}
    return WIFEXITED(status) ? WEXITSTATUS(status) : 1;
}
static void signExecutable(NSString *path, const Bytes &original, NSString *identifier) {
    NSData *ent = entitlementsOf(original);
    NSString *entPath = [NSTemporaryDirectory() stringByAppendingPathComponent:@"encore-fixture-ent.plist"];
    if (![ent writeToFile:entPath atomically:YES]) throw std::runtime_error("cannot write entitlements");
    int rc = run(@[kLdid, [@"-S" stringByAppendingString:entPath], @"-Cadhoc", [@"-I" stringByAppendingString:identifier], path]);
    unlink(entPath.fileSystemRepresentation);
    if (rc) throw std::runtime_error("ldid failed");
}
static void patchApp() {
    NSString *app = fixtureApp();
    if (!app) throw std::runtime_error("fixture app is not installed");
    NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:[app stringByAppendingPathComponent:@"Info.plist"]];
    NSString *version = [NSString stringWithFormat:@"%@ %@", info[@"CFBundleShortVersionString"] ?: @"", info[@"CFBundleVersion"] ?: @""];
    NSString *exeName = info[@"CFBundleExecutable"];
    NSString *exe = [app stringByAppendingPathComponent:exeName];
    if (isPatched(exe)) { printf("%s: already patched\n", kBundleID.UTF8String); return; }
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *rd = recordDir(), *orig = [rd stringByAppendingPathComponent:@"originals"];
    [fm removeItemAtPath:rd error:nil]; ensureDir(orig);
    NSString *origExe = [orig stringByAppendingPathComponent:exeName];
    NSString *origInfo = [orig stringByAppendingPathComponent:@"Info.plist"];
    struct stat st; if (stat(exe.fileSystemRepresentation, &st)) throw std::runtime_error("cannot stat executable");
    if (![fm copyItemAtPath:exe toPath:origExe error:nil] || ![fm copyItemAtPath:[app stringByAppendingPathComponent:@"Info.plist"] toPath:origInfo error:nil])
        throw std::runtime_error("cannot keep originals");
    Bytes original = readFile(exe);

    RewriteSettings S;
    S.compatPath = kEmbed.UTF8String;
    S.preferHostProviders = true;
    S.forced = lines([kData stringByAppendingPathComponent:@"forced.txt"]);
    S.splitOverlaySymbols = lines([kData stringByAppendingPathComponent:@"split-overlays.txt"]);
    encore_read_library(readFile(kLibrary), S.compatExports, S.reexportedLibraries);
    if (S.compatExports.empty()) throw std::runtime_error("empty compat exports");
    Findings found;
    auto exports = encore_cache_exports();
    RewriteReport report;
    Bytes out = encore_rewrite_macho(Bytes(original), S, found, *exports, false, report);
    lowerMinos(out);
    NSMutableDictionary *newInfo = [info mutableCopy];
    newInfo[@"MinimumOSVersion"] = @"15.6";
    NSData *infoData = [NSPropertyListSerialization dataWithPropertyList:newInfo format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    unsigned long long exeMode = st.st_mode & 07777;
    writeFile(exe, out.data(), out.size(), (mode_t)exeMode);
    writeFile([app stringByAppendingPathComponent:@"Info.plist"], infoData.bytes, infoData.length, 0644);
    NSString *fw = [app stringByAppendingPathComponent:@"Frameworks"];
    ensureDir(fw);
    NSString *dstLib = [fw stringByAppendingPathComponent:@"EncoreApps16.dylib"];
    [fm removeItemAtPath:dstLib error:nil];
    if (![fm copyItemAtPath:kLibrary toPath:dstLib error:nil]) throw std::runtime_error("cannot embed compat library");
    chmod(dstLib.fileSystemRepresentation, 0755);
    chown(dstLib.fileSystemRepresentation, 501, 501);
    signExecutable(exe, original, kBundleID);
    NSDictionary *record = @{@"path": app, @"version": version, @"executable": exeName, @"files": @[exeName, @"Info.plist"]};
    [record writeToFile:[rd stringByAppendingPathComponent:@"record.plist"] atomically:YES];
    printf("%s %s: patched (%d redirected, %d weak, %d stand-ins)\n", kBundleID.UTF8String, version.UTF8String, report.redirected, report.weakened, report.standIns);
}
static void restoreApp() {
    NSDictionary *record = [NSDictionary dictionaryWithContentsOfFile:[recordDir() stringByAppendingPathComponent:@"record.plist"]];
    if (!record) throw std::runtime_error("no original files kept");
    NSString *app = record[@"path"];
    NSString *orig = [recordDir() stringByAppendingPathComponent:@"originals"];
    NSFileManager *fm = NSFileManager.defaultManager;
    for (NSString *rel in record[@"files"]) {
        NSString *from = [orig stringByAppendingPathComponent:rel], *to = [app stringByAppendingPathComponent:rel];
        struct stat st; if (stat(from.fileSystemRepresentation, &st)) throw std::runtime_error("missing kept original");
        Bytes b = readFile(from);
        writeFile(to, b.data(), b.size(), st.st_mode & 07777);
    }
    unlink([[app stringByAppendingPathComponent:@"Frameworks/EncoreApps16.dylib"] fileSystemRepresentation]);
    rmdir([[app stringByAppendingPathComponent:@"Frameworks"] fileSystemRepresentation]);
    [fm removeItemAtPath:recordDir() error:nil];
    printf("%s: restored original files\n", kBundleID.UTF8String);
}
int main(int argc, char **argv) {
    @autoreleasepool {
        try {
            NSString *cmd = argc > 1 ? @(argv[1]) : @"";
            if ([cmd isEqual:@"auto"]) {
                NSString *app = fixtureApp();
                if (!app) return 0;
                NSString *exe = executableOf(app);
                if (exe && !isPatched(exe)) patchApp();
                return 0;
            }
            if ([cmd isEqual:@"patch"]) {
                if (argc > 2 && ![@(argv[2]) isEqual:kBundleID]) throw std::runtime_error("outside fixture allowlist");
                patchApp();
                return 0;
            }
            if ([cmd isEqual:@"restore"]) {
                if (argc > 2 && ![@(argv[2]) isEqual:kBundleID]) throw std::runtime_error("outside fixture allowlist");
                restoreApp();
                return 0;
            }
            if ([cmd isEqual:@"status"]) {
                NSString *app = fixtureApp(); NSString *exe = app ? executableOf(app) : nil;
                printf("app=%s patched=%d\n", app ? app.UTF8String : "missing", exe && isPatched(exe));
                return 0;
            }
            fprintf(stderr, "usage: encore-fixture-patch patch [id] | restore [id] | auto | status\n");
            return 2;
        } catch (const std::exception &e) {
            fprintf(stderr, "encore-fixture-patch: %s\n", e.what());
            return 1;
        }
    }
}
