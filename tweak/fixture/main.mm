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
extern "C" int proc_pidpath(int, void *, uint32_t);
static NSString *const kBundleID = @"dev.px86.encorecompatpatched";
static NSString *const kEmbed = @"@loader_path/Frameworks/EncoreApps16.dylib";
static NSString *const kApps = @"/var/containers/Bundle/Application";

// RootHide installs the package in a folder whose name changes with each jailbreak. launchd runs this program by that
// path, so the prefix can be read back from our own executable path (patcher/main.mm does the same).
static NSString *jailbreakRoot() {
    static NSString *root = [] {
        char path[4096] = {0}; NSString *own = proc_pidpath(getpid(), path, sizeof path) > 0 ? @(path) : @"";
        NSString *below = @"/usr/bin/encore-fixture-patch";
        return [own hasSuffix:below] ? [own substringToIndex:own.length - below.length] : @"";
    }();
    return root;
}
static NSString *jailbreakPath(NSString *path) { return [jailbreakRoot() stringByAppendingString:path]; }
// RootHide's tools read files inside its folder directly and the phone's own files below /rootfs.
static NSString *forTool(NSString *path) { return [@"/rootfs" stringByAppendingString:path]; }
static NSString *const kState = jailbreakPath(@"/var/lib/encore-lite");
static NSString *const kData = jailbreakPath(@"/usr/share/encore-lite");
static NSString *const kLibrary = jailbreakPath(@"/usr/lib/encore-lite/EncoreApps16.dylib");
static NSString *const kLdid = jailbreakPath(@"/usr/bin/ldid");
static NSString *const kLaunchState = @"/private/var/tmp/encore-fixture-launch.plist";

static Bytes readFile(NSString *path) {
    NSData *d = [NSData dataWithContentsOfFile:path options:NSDataReadingMappedIfSafe error:nil];
    if (!d) throw std::runtime_error(std::string("cannot read ") + path.UTF8String);
    const uint8_t *p = (const uint8_t *)d.bytes;
    return Bytes(p, p + d.length);
}
static void writeFile(NSString *path, const void *bytes, size_t size, const struct stat *like) {
    NSString *tmp = [path stringByAppendingString:@".encore-new"];
    int fd = open(tmp.fileSystemRepresentation, O_WRONLY | O_CREAT | O_TRUNC, 0755);
    if (fd < 0) throw std::runtime_error(std::string("cannot write ") + path.UTF8String);
    bool ok = true;
    for (size_t done = 0; ok && done < size;) {
        ssize_t n = write(fd, (const char *)bytes + done, size - done);
        if (n <= 0) ok = false; else done += (size_t)n;
    }
    if (like) ok = ok && !fchmod(fd, like->st_mode & 07777) && (geteuid() || !fchown(fd, like->st_uid, like->st_gid));
    ok = !close(fd) && ok;
    if (!ok || rename(tmp.fileSystemRepresentation, path.fileSystemRepresentation)) {
        int e = errno; unlink(tmp.fileSystemRepresentation);
        throw std::runtime_error(std::string("cannot write ") + path.UTF8String + ": " + strerror(e));
    }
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
static void writeLaunchState(NSString *app, NSString *version) {
    NSDictionary *state = @{@"bundle": kBundleID, @"path": app, @"version": version};
    if (![state writeToFile:kLaunchState atomically:YES]) throw std::runtime_error("cannot write launch state");
    chmod(kLaunchState.fileSystemRepresentation, 0644);
}
// Dopamine's RootHide trusts a re-signed app only if this file is beside it (patcher/main.mm does the same).
static NSString *trustMarker(NSString *app) { return [app.stringByDeletingLastPathComponent stringByAppendingPathComponent:@"_TrollStoreLite"]; }
static BOOL makeTrustMarker(NSString *app) {
    int fd = open(trustMarker(app).fileSystemRepresentation, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0644);
    if (fd < 0) {
        if (errno == EEXIST) return NO;
        throw std::runtime_error(std::string("cannot create ") + trustMarker(app).UTF8String + ": " + strerror(errno));
    }
    close(fd);
    return YES;
}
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
    NSString *entPath = [NSString stringWithFormat:@"/private/var/tmp/encore-fixture-ent-%d.plist", getpid()];
    if (![ent writeToFile:entPath atomically:YES]) throw std::runtime_error("cannot write entitlements");
    int rc = run(@[kLdid, [@"-S" stringByAppendingString:forTool(entPath)], @"-Cadhoc", [@"-I" stringByAppendingString:identifier], forTool(path)]);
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
    NSString *recordPath = [recordDir() stringByAppendingPathComponent:@"record.plist"];
    if (isPatched(exe)) {
        if (makeTrustMarker(app)) {
            NSMutableDictionary *record = [NSMutableDictionary dictionaryWithContentsOfFile:recordPath];
            if (record) { record[@"trustMarker"] = @YES; [record writeToFile:recordPath atomically:YES]; }
            printf("%s: added RootHide trust marker\n", kBundleID.UTF8String);
        }
        writeLaunchState(app, version);
        printf("%s: already patched\n", kBundleID.UTF8String);
        return;
    }
    unlink(kLaunchState.fileSystemRepresentation);
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *rd = recordDir(), *orig = [rd stringByAppendingPathComponent:@"originals"];
    [fm removeItemAtPath:rd error:nil]; ensureDir(orig);
    NSString *origExe = [orig stringByAppendingPathComponent:exeName];
    NSString *origInfo = [orig stringByAppendingPathComponent:@"Info.plist"];
    struct stat st, infoStat, folder;
    if (stat(exe.fileSystemRepresentation, &st)) throw std::runtime_error("cannot stat executable");
    if (stat([app stringByAppendingPathComponent:@"Info.plist"].fileSystemRepresentation, &infoStat)) throw std::runtime_error("cannot stat Info.plist");
    if (stat(app.fileSystemRepresentation, &folder)) throw std::runtime_error("cannot stat app folder");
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
    writeFile(exe, out.data(), out.size(), &st);
    writeFile([app stringByAppendingPathComponent:@"Info.plist"], infoData.bytes, infoData.length, &infoStat);
    NSString *fw = [app stringByAppendingPathComponent:@"Frameworks"];
    ensureDir(fw);
    (void)lchown(fw.fileSystemRepresentation, folder.st_uid, folder.st_gid);
    NSString *dstLib = [fw stringByAppendingPathComponent:@"EncoreApps16.dylib"];
    [fm removeItemAtPath:dstLib error:nil];
    if (![fm copyItemAtPath:kLibrary toPath:dstLib error:nil]) throw std::runtime_error("cannot embed compat library");
    chmod(dstLib.fileSystemRepresentation, st.st_mode & 07777);
    if (geteuid() == 0) (void)chown(dstLib.fileSystemRepresentation, st.st_uid, st.st_gid);
    signExecutable(exe, original, kBundleID);
    chmod(exe.fileSystemRepresentation, st.st_mode & 07777);
    if (geteuid() == 0) (void)chown(exe.fileSystemRepresentation, st.st_uid, st.st_gid);
    BOOL marker = makeTrustMarker(app);
    NSDictionary *record = @{@"path": app, @"version": version, @"executable": exeName, @"files": @[exeName, @"Info.plist"], @"trustMarker": @(marker)};
    [record writeToFile:recordPath atomically:YES];
    writeLaunchState(app, version);
    printf("%s %s: patched (%d redirected, %d weak, %d stand-ins)\n", kBundleID.UTF8String, version.UTF8String, report.redirected, report.weakened, report.standIns);
}
static void restoreApp() {
    NSDictionary *record = [NSDictionary dictionaryWithContentsOfFile:[recordDir() stringByAppendingPathComponent:@"record.plist"]];
    if (!record) throw std::runtime_error("no original files kept");
    NSString *app = record[@"path"];
    NSString *orig = [recordDir() stringByAppendingPathComponent:@"originals"];
    NSFileManager *fm = NSFileManager.defaultManager;
    unlink(kLaunchState.fileSystemRepresentation);
    for (NSString *rel in record[@"files"]) {
        NSString *from = [orig stringByAppendingPathComponent:rel], *to = [app stringByAppendingPathComponent:rel];
        struct stat st; if (stat(from.fileSystemRepresentation, &st)) throw std::runtime_error("missing kept original");
        Bytes b = readFile(from);
        writeFile(to, b.data(), b.size(), &st);
    }
    unlink([[app stringByAppendingPathComponent:@"Frameworks/EncoreApps16.dylib"] fileSystemRepresentation]);
    rmdir([[app stringByAppendingPathComponent:@"Frameworks"] fileSystemRepresentation]);
    if ([record[@"trustMarker"] boolValue]) unlink(trustMarker(app).fileSystemRepresentation);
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
                if (exe) patchApp();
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
