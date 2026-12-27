module ParsePragmaOperand where

x :: Double
x = 1 / {-# SCC ann #-} 2 / 2

y :: Int
y = 1 + {-# SCC "one" #-} {-# SCC two #-} negate 5 :: Int

z :: Int -> Int
z = (1 + {-# SCC "a-name-that-is-so-long-that-it-needs-a-line-of-its-own" #-} 2 *)

fine :: Int
fine = {-# SCC whole #-} 1 + {-# SCC last #-} 2
