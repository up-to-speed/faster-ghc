{-# LANGUAGE TypeFamilies #-}
module ParseFamilyHead where

type family F (Maybe a) b where
  F (Maybe Int) Bool = Int
