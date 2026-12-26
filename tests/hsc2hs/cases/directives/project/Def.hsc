module Def where
#include <stddef.h>
#def struct point { int x, y; };
#def typedef struct point Point;
#def inline int twice (int n) { return n * 2; }
#def int counter;
#def int start = 7;
#{def
void put (Point *p,
          int v)
{
    p->x = v;
}
}
#def static int hidden (void) { return 1; }
#define LIMIT 10
#define WITH(x) x
n = #size Point
l = #const LIMIT
foreign import ccall "twice" twice :: Int -> Int
#if LIMIT > 5
large = True
#endif
