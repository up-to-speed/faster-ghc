// Keeps the parts of each object file near each other in memory, for the server that runs splices.
//
// On macOS GHC's runtime linker maps every section of an object where the system finds room first. The lowest 2 GB fill up in a big project, and the next free
// addresses lie beyond the system's shared libraries. An object with a section on each side can't be linked: its relocations reach 2 or 4 GB, and the runtime ends
// the process ("Relocation target for PAGE21 out of range"). So the linker gets addresses of its own here, one after another.
#if defined(__APPLE__)
#include <dlfcn.h>
#include <mach-o/loader.h>
#include <mach/mach.h>
#include <stdatomic.h>
#include <stdint.h>
#include <sys/mman.h>
#include <unistd.h>

extern int loadObj(const char *path);

static _Atomic uintptr_t next;
static uintptr_t start, end;

// `mmap` for GHC's runtime. Only its linker asks for memory without a file and without an address.
static void *map_near(void *at, size_t size, int prot, int flags, int fd, off_t offset) {
    if (at == NULL && (flags & MAP_ANON)) {
        size_t page = (size_t)getpagesize();
        uintptr_t here = atomic_fetch_add(&next, (size + page - 1) / page * page);
        if (here + size <= end) return mmap((void *)here, size, prot, flags | MAP_FIXED, fd, offset);
    }
    return mmap(at, size, prot, flags, fd, offset);
}

// Whether the runtime uses `map_near` from now on.
int fhc_keep_near(void) {
    const size_t room = (size_t)1 << 38;
    Dl_info runtime;
    if (!dladdr((void *)loadObj, &runtime)) return 0;
    void *range = mmap(NULL, room, PROT_NONE, MAP_ANON | MAP_PRIVATE | MAP_NORESERVE, -1, 0);
    if (range == MAP_FAILED) return 0;
    next = start = (uintptr_t)range;
    end = start + room;
    // The runtime calls `mmap` through a pointer in its library's tables of other libraries' symbols.
    const struct mach_header_64 *header = runtime.dli_fbase;
    const char *command = (const char *)(header + 1);
    uintptr_t slide = 0;
    int replaced = 0;
    for (uint32_t i = 0; i < header->ncmds; i++, command += ((const struct load_command *)command)->cmdsize) {
        const struct segment_command_64 *segment = (const void *)command;
        if (segment->cmd != LC_SEGMENT_64) continue;
        // The first segment with contents begins with the header.
        if (segment->fileoff == 0 && segment->filesize > 0) slide = (uintptr_t)header - segment->vmaddr;
        const struct section_64 *section = (const void *)(segment + 1);
        for (uint32_t k = 0; k < segment->nsects; k++) {
            uint32_t type = section[k].flags & SECTION_TYPE;
            if (type != S_NON_LAZY_SYMBOL_POINTERS && type != S_LAZY_SYMBOL_POINTERS) continue;
            void **pointers = (void **)(section[k].addr + slide);
            for (uint64_t n = 0; n < section[k].size / sizeof(void *); n++) {
                if (pointers[n] != (void *)mmap) continue;
                // The system makes some of these tables read-only once a library is loaded.
                if (vm_protect(mach_task_self(), (vm_address_t)&pointers[n], sizeof(void *), 0, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS) continue;
                pointers[n] = (void *)map_near;
                replaced = 1;
            }
        }
    }
    return replaced;
}

// How many bytes the linker has asked for so far, as far as they came from `map_near`.
size_t fhc_near_used(void) { return next - start; }
#endif
