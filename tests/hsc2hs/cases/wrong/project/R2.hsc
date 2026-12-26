module R2 where
#include <stdlib.h>
#let stop x = "%d", (abort (), 1)
x = #stop 1
