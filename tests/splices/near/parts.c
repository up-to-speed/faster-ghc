// An object whose code fits into a small gap and whose data don't: the linker has to find a place for each.
static int few = 40;
static int many[1 << 18] = {1, 2, 3};

int fhc_parts(int n) { return few + many[n]++; }
