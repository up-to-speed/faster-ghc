#include "outer.h"
#include <stdio.h>

int plain(int a) {
	int unused = a;
    return printf("%s\n", a);
}
