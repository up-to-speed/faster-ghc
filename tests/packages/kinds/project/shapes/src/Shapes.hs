{-# LANGUAGE ForeignFunctionInterface #-}
module Shapes (area, corners, greeting, about) where

import Corners (corners)
import Data.Version (showVersion)
import Foreign.C.Types (CInt (..))
import qualified PackageInfo_shapes as Info
import Paths_shapes (getDataFileName, version)

foreign import ccall unsafe "area.h shapes_area" c_area :: CInt -> CInt -> CInt

area :: Int -> Int -> Int
area w h = fromIntegral (c_area (fromIntegral w) (fromIntegral h))

greeting :: IO String
greeting = getDataFileName "data/greeting.txt" >>= readFile

about :: String
about = Info.name ++ " " ++ showVersion version ++ ": " ++ Info.synopsis
