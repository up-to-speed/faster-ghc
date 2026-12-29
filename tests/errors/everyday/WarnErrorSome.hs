-- flags: -Wall -Werror=incomplete-patterns -Wwarn=unused-imports -Wno-missing-signatures
module WarnErrorSome where

import Data.List

f x = 3

g :: Maybe a -> Int
g Nothing = 3
