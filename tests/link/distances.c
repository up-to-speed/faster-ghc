#include <stdio.h>
#include <string.h>

extern char table[], here[];

int main(void) {
    for (long i = 0; i < 40000; i++) {
        long distance;
        memcpy(&distance, table + 8 * i, 8);
        if (distance != here - table + i) { printf("distance %ld is %ld\n", i, distance); return 1; }
    }
    puts("all distances are right");
    return 0;
}
