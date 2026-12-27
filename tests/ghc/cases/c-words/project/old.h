static inline int old_way(int x) { return x; }
int old_way_out(int x) __attribute__((deprecated("use another")));
static inline int unused_one(void) { return old_way_out(1); }
