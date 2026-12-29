{-# LANGUAGE OverloadedStrings #-}
module Strings where

import Data.String (IsString (..))
import qualified Data.Text as T

newtype Name = Name T.Text

a :: Name
a = "x"

b :: Int
b = "3"

c :: T.Text
c = "a" <> show 3

d = length "abc"

e :: T.Text -> Bool
e "x" = True
e 'y' = False
e _ = True

f :: String
f = T.unpack "a" ++ T.pack "b"

g :: Name -> Bool
g "x" = True
g _ = False
