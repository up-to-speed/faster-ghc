static char changed[] = "foo";
static char empty[4];
static const char fixed[] = "fixed";
#define hsc_set(x) changed[0] = x; empty[0] = x;
