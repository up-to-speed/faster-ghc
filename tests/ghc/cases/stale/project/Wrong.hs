{-# LANGUAGE DataKinds #-}
module Wrong where
import Data.Proxy
wrong :: Proxy "a\0b" -> Proxy "\xDC00\&1"
wrong p = p
