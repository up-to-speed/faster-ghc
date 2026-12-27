module ParseCapi where

foreign import capi "math.h sin" csin :: Double -> Double
