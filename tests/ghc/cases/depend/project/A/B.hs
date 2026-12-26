{-# LANGUAGE CPP #-}
module A.B (T(..), size, f) where
import Data.List (sortBy)
import qualified Data.Map as M
data T = L | N T Int T deriving (Eq, Show)
size :: T -> Int
size L = 0
size (N a _ b) = size a + 1 + size b
#if MIN_VERSION_base(4,18,0)
f :: M.Map Int T -> [Int]
f m = sortBy compare (map size (M.elems m))
#else
f = 1
#endif
