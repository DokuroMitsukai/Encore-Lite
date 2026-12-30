// Swift runtime entry points added after iOS 13.1, emitted by newer compilers.
#include <dlfcn.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>

typedef const void *(*enc_tbm_fn)(const char *, size_t, const void *, const void *const *);

// iOS 13.1 has the four-argument lookup; the metadata-state variant is iOS 13.4+.
__attribute__((visibility("default")))
const void *swift_getTypeByMangledNameInContextInMetadataState(size_t metadataState,
    const char *name, size_t length, const void *context, const void *const *arguments) {
    (void)metadataState;
    static enc_tbm_fn lookup;
    if (!lookup) lookup = (enc_tbm_fn)dlsym(RTLD_DEFAULT, "swift_getTypeByMangledNameInContext");
    return lookup ? lookup(name, length, context, arguments) : NULL;
}

// Swift 6 coroutine accessors allocate their frame through this entry point and free it with free().
__attribute__((visibility("default")))
void *swift_coroFrameAlloc(size_t size, uint32_t allocatorId) {
    (void)allocatorId;
    return malloc(size ? size : 1);
}

// Returning false makes newer stdlib bulk allocations fall back to the heap.
__attribute__((visibility("default")))
_Bool swift_stdlib_isStackAllocationSafe(size_t byteCount, size_t alignment) {
    (void)byteCount;
    (void)alignment;
    return 0;
}

// Debugger hook for typed throws; no runtime state is required for correct unwinding.
__attribute__((visibility("default")))
void swift_willThrowTypedImpl(void *value, const void *type, const void *errorConformance) {
    (void)value;
    (void)type;
    (void)errorConformance;
}
