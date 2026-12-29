module Two where

import Names

newtype Two a = Two (Numbered Bool a)

two :: Two Char
two = Two (Counted (\s -> Plain ('2', s)))
