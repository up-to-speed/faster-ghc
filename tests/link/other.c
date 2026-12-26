#include <stdlib.h>
int other_value = 100, other_numbers[100] = {[7] = 1000, [42] = 42};
int common_value;
double other_ratio = 0.25;
const char *const other_names[] = {"first", "second"};
__attribute__((visibility("hidden"))) int hidden_value = 11;
int other_function(int n) { return n * other_numbers[7]; }
int other_choice(int n) {
    void *p = malloc(16);
    free(p);
    common_value += n;
    return p ? n + common_value : 0;
}
// Asks the linker for a distance.
__asm__(".section __DATA,__data\n.p2align 3\n.globl _distances\n_distances:\n.quad _other_function - _other_choice\n.long _other_value - _hidden_value\n.long 7\n");
