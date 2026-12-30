-- | The same for a group behind @where@, which belongs to the place of the equation. The inner group ends before the semicolon.
module Group (choice) where

choice :: Maybe Int -> Int
choice (Just 1) = two
 where
  two :: Int
  two = other
    where
      other = 2
  