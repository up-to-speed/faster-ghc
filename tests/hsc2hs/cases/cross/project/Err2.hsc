module Err2 where
x = 1
#ifdef NOT
#error no good
#endif
