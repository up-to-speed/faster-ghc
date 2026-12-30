/* clock.c: prints the clock in GHz that a program gets now, for times.py. It is measured with a chain of additions, which takes a cycle for each one. Prints nothing on x86-64, whose processors may
   skip such additions. */
#include <stdio.h>
#include <time.h>

int main(void) {
#ifdef __aarch64__
    const long rounds = 6250000;
    double best = 0;
    /* The best of five tries, because other programs may interrupt one. Each takes about 12 ms. */
    for (int i = 0; i < 5; i++) {
        struct timespec from, to;
        unsigned long x = 1;
        clock_gettime(CLOCK_MONOTONIC, &from);
        for (long n = 0; n < rounds; n++)
            __asm__ volatile("add %0,%0,#1\n add %0,%0,#1\n add %0,%0,#1\n add %0,%0,#1\n add %0,%0,#1\n add %0,%0,#1\n add %0,%0,#1\n add %0,%0,#1\n" : "+r"(x));
        clock_gettime(CLOCK_MONOTONIC, &to);
        double ghz = 8 * rounds / ((to.tv_sec - from.tv_sec) * 1e9 + (to.tv_nsec - from.tv_nsec));
        if (ghz > best) best = ghz;
    }
    printf("%.2f\n", best);
#endif
    return 0;
}
