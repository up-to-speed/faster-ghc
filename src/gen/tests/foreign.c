/* C functions for foreign.stg. */
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <unistd.h>
#include "Rts.h"

double many(int a, double b, int8_t c, float d, int16_t e, int64_t f, uint8_t g, int h, int i, int j, int8_t k, int8_t l,
            int16_t m, double n, double o, double p, double q, double r, double s, double t, float u, double v, int8_t w) {
    return a + b * 2 + c * 3 + d * 4 + e * 5 + f * 6 + g * 7 + h * 8 + i * 9 + j * 10 + k * 11 + l * 12 + m * 13 + n * 14 +
           o * 15 + p * 16 + q * 17 + r * 18 + s * 19 + t * 20 + u * 21 + v * 22 + w * 23;
}
int8_t negative8(int8_t x) { return x - 100; }
uint8_t wrap8(uint8_t x) { return x + 200; }
int16_t negative16(int x) { return (int16_t)(x - 30000); }
uint32_t large32(void) { return 0xFFFFFFF0u; }
int32_t negative32(int32_t x) { return -x; }
float half(float x) { return x / 2; }
int64_t sum_bytes(const uint8_t *p, int64_t n) { int64_t s = 0; for (int64_t i = 0; i < n; i++) s += p[i]; return s; }
int64_t twice(int64_t x) { return x * 2; }
int64_t table[4] = {10, 20, 30, 40};
int64_t add_all(int n, ...) {
    va_list l; va_start(l, n);
    int64_t s = 0;
    for (int i = 0; i < n; i++) s += va_arg(l, int);
    va_end(l);
    return s;
}
/* Runs a garbage collection while a thread is inside a safe call. */
int64_t collect(int64_t x, double y, int8_t z) { performMajorGC(); return x + (int64_t)y + z; }
void wait_a_little(int us) { usleep(us); }
