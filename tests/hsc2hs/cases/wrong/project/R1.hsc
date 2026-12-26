module R1 where
#include <stdlib.h>
#let stop x = "%d", (exit (3), 1)
x = #stop 1
