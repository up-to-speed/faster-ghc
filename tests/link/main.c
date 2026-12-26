// Every way that code and data refer to things in this file, in the other one, and in libraries.
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern int other_value, other_numbers[100];
extern const char *const other_names[];
extern double other_ratio;
extern int common_value;
extern char **environ;
int other_function(int), other_choice(int);
__attribute__((visibility("hidden"))) extern int hidden_value;

static int local_value = 5;
static char zeros[100000] __attribute__((aligned(4096)));
static char bytes[33] = {1, 2, 3};
static short shorts[9] = {4, 5, 6};
static long longs[5] = {7, 8, 9};
static __attribute__((aligned(16))) float vector[4] = {1.5f, 2.5f, 3.5f, 4.5f};

// Pointers in data: to this file, to the other one, into the middle of things, and to libraries.
int *pointers[] = {&local_value, &other_value, &other_numbers[7], &hidden_value, &common_value, 0};
int (*functions[])(int) = {other_function, other_choice, abs};
char **far[] = {(char **)((char *)&environ + 7), (char **)((char *)&environ + 4096), (char **)((char *)&environ - 8), (char **)((char *)&stdout + 4096)};
FILE **output = &stdout;
const char *const words[] = {"one", "two", "three"};
// The compiler writes this as a distance.
static const char *name(int i) {
    switch (i) {
    case 0: return "zero"; case 1: return "one"; case 2: return "two"; case 3: return "three";
    case 4: return "four"; case 5: return "five"; case 6: return "six"; case 7: return "seven"; default: return "many";
    }
}

static int started;
// Without the name of a section the compiler puts this into one of its own.
__attribute__((constructor, section("__TEXT,__text"))) static void start(void) { started = 41; }
__attribute__((destructor, section("__TEXT,__text"))) static void stop(void) { puts("stopped"); }

static int by_value(const void *a, const void *b) { return *(const long *)a > *(const long *)b ? 1 : -1; }

int main(int argc, char **argv) {
    int sum = 0;
    for (int i = 0; pointers[i]; i++) sum += *pointers[i];
    for (int i = 0; i < 3; i++) sum += functions[i](-i - argc);
    printf("%d %d %d %s %s\n", sum, started, other_numbers[42], other_names[1], words[2]);
    zeros[99999] = 3;
    bytes[1] += zeros[99999];
    printf("%d %d %ld %g %g\n", bytes[1] + bytes[32], shorts[2], longs[1], vector[2] * 2, other_ratio);
    for (int i = 0; i < 9; i++) fputs(name(i), *output);
    long sorted[] = {5, 3, argc, 4};
    qsort(sorted, 4, sizeof(long), by_value);
    printf("\n%ld %ld %g %d\n", sorted[0], sorted[3], sin(0.5 * argc), environ != 0 && (char *)far[1] - (char *)far[2] == 4104);
    fprintf(stderr, "%zu\n", strlen(argv[0]) > 0 ? (size_t)1 : 0);
    return hidden_value - 11;
}
