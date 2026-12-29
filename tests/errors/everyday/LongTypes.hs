module LongTypes where

import qualified Data.Map as Map

type Handler = Map.Map String (Either (Maybe Int) [String]) -> Either String (Map.Map Int (Maybe [String])) -> IO (Either String (Map.Map String Int))

handler :: Handler
handler table result = do
  let entries = Map.toList table
  mapM_ (\(name, value) -> either (print . fmap (+ 1)) (mapM_ putStrLn . concat) value) entries
  return (fmap (Map.map (maybe 0 length)) result)

chain :: Either String (Map.Map Int (Maybe [String])) -> Either String (Map.Map String (Maybe [Int]))
chain = fmap (Map.mapKeys show . Map.map (fmap (map read . words)))

literal :: [(String, [(Int, Maybe String)])]
literal =
  [ ("first", [(1, Just "a"), (2, Nothing), (3, Just 'c')])
  , ("second", [(1, Just "a"), ("2", Nothing)])
  , ("third", [(1, Just "a"), (2, Nothing, 3)])
  ]
