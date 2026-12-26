-- | Names that some import leaves out, or that another name is like
module ImportNames where

import Data.List (sort, sortBy)
import qualified Data.Map as M
import qualified Data.Map.Strict as Map (insert, empty)
import Data.Maybe hiding (fromJust)
import qualified Data.Set

a = sortOn negate [1 :: Int]
b = M.insrt 1 2 M.empty
c = Map.lookup 1 Map.empty
d = fromJust (Just 1)
e = Set.empty
f = Data.Set.emptyy
g = Foo.bar 1
h = mapMaybee id []
i = foldl' (+) 0 [1, 2]
j = fromMaybe 1 nothing

k :: Mapp Int Int
k = undefined

l :: M.Mapp Int Int
l = undefined

m :: Set.Set Int
m = undefined

n :: maybe Int
n = undefined

o :: Maybe a -> Eithr a b
o = undefined
