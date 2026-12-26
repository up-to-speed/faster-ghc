module C.Deep.Three where
#include "sizes.h"
import C.Four (four)

three :: Int
three = #{const sizeof(NAME)} + four
