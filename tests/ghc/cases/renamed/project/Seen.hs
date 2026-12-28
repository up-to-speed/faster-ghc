module Seen where

import qualified M
import N (Seq, (|>))

sizes :: M.Map Int (Seq Char)
sizes = M.adjust (|> 'x') 1 M.empty
