import Early
import Late (Late (Late))
import qualified Shapes
import Lines

main = do
  print (late (Early (Late [None])))
  mapM_ print [minBound .. maxBound :: Shapes.Colour]
  putStrLn greeting
