#include "words.h"
#include "Rts.h"
int words(void) { return WORDS * sizeof(StgWord); }
#if defined(THREADED_RTS)
int threaded = 1;
#endif
#if defined(__PIC__)
int pic = __PIC__;
#endif
