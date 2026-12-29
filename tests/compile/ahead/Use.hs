-- | GHC's code generator asks whether `two` may be a function, and is the first to look inside `Two` for that. It never asks about `one`, which has the same synonym
-- inside. So what it reads for `Numbered`, which nothing has looked at before, belongs to `two`.
module Use where

import One
import Two

use :: One Char -> Bool -> (One Char, Two Char)
use one b = case b of
  True -> (one, two)
  False -> (one, two)
