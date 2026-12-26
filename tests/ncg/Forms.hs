{-# LANGUAGE MagicHash, UnboxedTuples, ForeignFunctionInterface, CApiFFI #-}
-- | A bit of everything: closures, data, numbers of all kinds, foreign calls, arrays, exceptions, a large
-- switch, and functions with more variables than there are machine registers.
module Forms (module Forms) where

import Control.Concurrent.MVar
import Control.Exception
import Data.Bits
import Data.Char (ord)
import Data.Int
import Data.Word
import Foreign
import Foreign.C.Types
import GHC.Exts
import qualified Data.Map.Strict as Map

data Shape = Circle Double | Square { side :: !Double, name :: String } | Dot
  deriving (Eq, Ord, Show, Read)

data Colour = Red | Green | Blue | Cyan | Magenta | Yellow | Black | White
  deriving (Eq, Ord, Show, Enum, Bounded)

class Area a where
  area :: a -> Double
  area _ = 0
  label :: a -> String

instance Area Shape where
  area (Circle r) = pi * r * r
  area (Square s _) = s * s
  area Dot = 0
  label = show

foreign import ccall unsafe "math.h fma" c_fma :: Double -> Double -> Double -> Double
foreign import ccall unsafe "math.h ldexpf" c_ldexpf :: Float -> CInt -> Float
foreign import ccall safe "stdlib.h qsort" c_qsort :: Ptr Int32 -> CSize -> CSize -> FunPtr (Ptr Int32 -> Ptr Int32 -> IO CInt) -> IO ()
foreign import ccall "dynamic" call :: FunPtr (Int8 -> Word16 -> Float -> IO Int64) -> Int8 -> Word16 -> Float -> IO Int64

mix :: Int8 -> Word8 -> Int16 -> Word16 -> Int32 -> Word32 -> Int64 -> Word64 -> Int
mix a b c d e f g h =
  fromIntegral (a * 3 `quot` 5 + fromIntegral b) + fromIntegral (c `rem` 7 `xor` fromIntegral d) * 11
    - fromIntegral (e `div` 9 .|. fromIntegral f) + fromIntegral (g `shiftR` 3 .&. fromIntegral (h `rotateL` 13))
    + popCount h + countLeadingZeros f + fromIntegral (byteSwap32 f) + fromIntegral (complement d)

floats :: Double -> Float -> Int -> (Double, Float, Int)
floats x y n = (sqrt x + sin (fromIntegral n) ** x - c_fma x x 2.5, realToFrac x * y / 3 + c_ldexpf y 4, truncate x + round y)

wide :: Int# -> Int# -> Int# -> Int# -> Int# -> Double# -> Double# -> (# Int#, Double# #)
wide a b c d e x y =
  let !p = a *# b; !q = c -# d; !r = e +# a; !s = b *# c; !t = d *# e; !u = a -# e; !v = b +# d; !w = c *# a
      !k = p +# q; !l = r *# s; !m = t -# u; !n = v *# w; !f = x *## y; !g = x +## y; !h = x -## y
  in case k ># l of
      1# -> (# k *# l +# m *# n +# p *# q +# r *# s +# t *# u +# v *# w +# k, f +## g *## h #)
      _ -> (# uncheckedIShiftL# k 3# +# notI# l +# quotInt# m (n +# 1#) +# remInt# p 17#, sqrtDouble# f /## g #)

colour :: Colour -> Int -> Int
colour c n = case c of
  Red -> n + 1
  Green -> n * 2
  Blue -> n - 3
  Cyan -> n `div` 4
  Magenta -> n `mod` 5
  Yellow -> negate n
  Black -> 0
  White -> maxBound

word :: String -> Maybe Int
word "one" = Just 1
word "two" = Just 2
word ('x' : xs) = Just (sum (map ord xs))
word _ = Nothing

table :: Map.Map String [Int]
table = Map.fromListWith (++) [(show (i `mod` 7), [i]) | i <- [1 .. 100]]

loop :: Int -> Int -> Int
loop 0 acc = acc
loop n acc = loop (n - 1) (acc + n * n)

transfer :: MVar Int -> IO Int
transfer v = mask $ \restore -> do
  n <- takeMVar v
  r <- restore (evaluate (100 `div` n)) `catch` \e -> case e of
    DivideByZero -> return 0
    _ -> throwIO e
  putMVar v (n + r)
  allocaArray 4 $ \p -> do
    pokeArray p [fromIntegral n, 3, 1, 2 :: Int32]
    xs <- peekArray 4 p
    return (r + sum (map fromIntegral xs))

main :: IO ()
main = do
  v <- newMVar 7
  transfer v >>= print
  print (mix 1 2 3 4 5 6 7 8, floats 2 3 4, map (`colour` 9) [minBound ..], word "xyz", loop 10 0)
  print (case wide 1# 2# 3# 4# 5# 6.0## 7.0## of (# i, d #) -> (I# i, D# d))
  print (Map.toList table, sort' [Circle 1, Square 2 "s", Dot], map area [Circle 2, Dot])
  where sort' = Map.keys . Map.fromList . map (\x -> (x, ()))
