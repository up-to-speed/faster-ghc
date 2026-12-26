module Maps where
import qualified Data.Map as M
f :: M.Map Int Int -> [Int]
f m = map negate (M.elems m)
