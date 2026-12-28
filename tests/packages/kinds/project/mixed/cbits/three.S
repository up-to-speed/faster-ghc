#ifdef __APPLE__
#define NAME(x) _##x
#else
#define NAME(x) x
#endif
    .text
    .globl NAME(three)
    .p2align 2
NAME(three):
#ifdef __aarch64__
    mov w0, #3
    ret
#else
    movl $3, %eax
    ret
#endif
