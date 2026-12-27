// Takes all memory below the system's shared libraries but for gaps of less than 1 MB, as a long session in a big project does.
#include <signal.h>
#include <stdint.h>
#include <sys/mman.h>
#include <unistd.h>

// The runtime ends the process with `abort`; without this, macOS would file a crash report each time.
static void ended(int signal) { (void)signal; _exit(66); }

void fill(void) {
    char *low = NULL;
    signal(SIGABRT, ended);
    for (size_t piece = 64 << 20; piece >= 1 << 20; piece /= 64)
        for (;;) {
            char *p = mmap(NULL, piece, PROT_NONE, MAP_ANON | MAP_PRIVATE | MAP_NORESERVE, -1, 0);
            if (p == MAP_FAILED) break;
            if ((uintptr_t)p > 0x180000000) { munmap(p, piece); break; }
            low = p;
        }
    // One gap that is there for certain.
    if (low) munmap(low + (512 << 10), 64 << 10);
}
