{-# LANGUAGE TemplateHaskell #-}
module Held where
import Data.Kind (Type)
import Language.Haskell.TH (pprint, reify, stringE)
import Lid

lidded :: Lid a -> Bool
lidded (Lid _) = True
lidded _ = False

-- `Holds` isn't declared before the next splice, but `close` mentions it.
asked :: String
asked = $(reify 'close >>= stringE . pprint)

$(pure [])

class Holds (a :: Type) where hold :: a -> Int
data Box = Box Int
instance Holds Box where hold (Box n) = n

$(pure [])

inside :: Lid Box -> Int
inside l = maybe 0 hold (open l) + (if lidded (close (Box 1)) then 1 else 0)
