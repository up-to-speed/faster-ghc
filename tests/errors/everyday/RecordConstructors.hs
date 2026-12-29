module RecordConstructors where

data Shape = Circle { radius :: Double } | Square { side :: Double, tag :: String }

wrongField :: Shape
wrongField = Circle { side = 3 }

wrongPattern :: Shape -> Double
wrongPattern Circle { side = s } = s

noneHasBoth :: Shape -> Shape
noneHasBoth s = s { radius = 1, side = 2 }
