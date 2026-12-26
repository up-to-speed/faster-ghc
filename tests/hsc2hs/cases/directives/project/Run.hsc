module Run where
#include <string.h>
#include <stdlib.h>
#let len s = "%lu", (unsigned long) strlen (s)
#let env s = "%s", getenv (s) ? "set" : "unset"
#let half x = "%.2f", (double) (x) / 2
#let rep n = "%*d", (int) (n), 5
a = #len "four"
b = #env "HSC_UNSET"
c = #half 5
d = #rep 6
