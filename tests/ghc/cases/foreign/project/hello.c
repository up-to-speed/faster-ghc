#include "HsFFI.h"
#include <stdio.h>
#ifdef X
int x = X;
#endif
int hello(void) { printf("hello\n"); return MIN_VERSION_GLASGOW_HASKELL(9,8,4,0); }
