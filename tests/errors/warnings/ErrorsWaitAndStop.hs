-- flags: -fdefer-type-errors -Wunused-top-binds -Werror=deferred-out-of-scope-variables
-- With -Werror a kind of them stops the compiler, but only after the desugarer. So everything else is told, too.
module ErrorsWaitAndStop (both, other) where

both :: Int -> Int
both n = nowhere n + length n

other :: Bool
other = 'x'

unused :: Int
unused = 1
