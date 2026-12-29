-- flags: -Wunused-top-binds -Wunused-local-binds -Wunused-matches -Wunused-imports -Wunused-do-bind -Wunused-foralls
{-# LANGUAGE RankNTypes, RecordWildCards #-}
module WarnUnused (main) where

import Data.List (sort, sortBy)
import Data.Maybe
import Prelude hiding (lookup)
import qualified Data.Set
import qualified Data.Map as Map

data Hidden = Hidden { hiddenField :: Int } | Other

type Alias = Int

class Unused a where unusedMethod :: a

f :: forall a b. a -> a
f x = let y = 3; _z = 4 in x

g a@(b, c) = b

h Hidden {..} = 3

rec' n = if n then rec' n else 3

main :: IO ()
main = do
  _ <- return 3
  return 4
  let (p, q) = (1, 2)
  print (Map.size Map.empty + p)
