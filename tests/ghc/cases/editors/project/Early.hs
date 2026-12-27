module Early where
import Late
data Early = Early { inner :: Late } | None
late :: Early -> Int
late (Early l) = count l
late None = 0
