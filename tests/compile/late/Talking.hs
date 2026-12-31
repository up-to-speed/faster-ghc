-- | A class whose method takes something that "Deaf" doesn't look at.
module Talking (Talker (..), Talk, Message (..)) where

data Message = Said String | Whispered String Int

type Talk = [Message]

class Talker t where
  answer :: t -> Talk -> Maybe t -> IO (Either String [String])
  silence :: t -> Int -> [Int]
