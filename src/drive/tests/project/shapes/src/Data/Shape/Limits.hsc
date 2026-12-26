module Data.Shape.Limits (limit) where
#include "area.h"

limit :: Int
#if __GLASGOW_HASKELL__ < 900 || !MIN_VERSION_base(4,0,0)
limit = 0
#else
limit = #{const SHAPE_LIMIT}
#endif
