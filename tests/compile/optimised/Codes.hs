{-# OPTIONS_GHC -O #-}
{-# LANGUAGE PatternSynonyms, ViewPatterns #-}
module Codes (Code, pattern Fine, pattern Broken, Angle, pattern Turned, pattern Straight, Moment, pattern Moment) where

import Data.Char (GeneralCategory)
import Data.Complex (Complex (..))
import Data.Version (Version (..))

newtype Code = Code Int

pattern Fine :: GeneralCategory -> Code
pattern Fine c <- Code (toEnum -> c) where Fine c = Code (fromEnum c)

pattern Broken :: Code
pattern Broken = Code (-1)

{-# COMPLETE Fine, Broken :: Code #-}

newtype Angle = Angle (Maybe (Complex Double, Version))

pattern Turned :: Complex Double -> Version -> Angle
pattern Turned c v = Angle (Just (c, v))

pattern Straight :: Angle
pattern Straight = Angle Nothing

{-# COMPLETE Turned, Straight :: Angle #-}

newtype Moment = Inside (Int, Version)

pattern Moment :: Int -> Version -> Moment
pattern Moment n v = Inside (n, v)

{-# COMPLETE Moment #-}
