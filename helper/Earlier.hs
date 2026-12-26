{-# LANGUAGE BangPatterns #-}
-- | A finished database that a new one starts from. Its packages are in it already, so GHC needn't read them again.
--
-- Everything keeps its number: the new database has the old one's records first, in every section.
module Earlier (Earlier (..), readEarlier, sectionOf, earlierUnits, earlierModules, familyModules, findString, findEntity) where

import Control.Monad
import Data.Bits
import qualified Data.ByteString as B
import qualified Data.ByteString.Unsafe as B
import qualified Data.IntMap.Strict as IntMap
import Data.Word
import Foreign.Ptr
import Foreign.Storable
import System.IO

import GHC.Data.FastString
import GHC.Unit

import Tables

data Earlier = Earlier
  { records :: [Buf]
    -- ^ The sections from WORDS on that the exporter writes, in their order.
  , offsets :: Buf
  , bytes :: Bytes
  , strings, entities :: Hashed
    -- ^ STR_HASH and ENT_HASH.
  }

-- | A lookup table: its slots, and how many there are less one.
data Hashed = Hashed !Buf !Int

readEarlier :: FilePath -> IO Earlier
readEarlier file = withBinaryFile file ReadMode $ \h -> do
  let headerWords = 48
  header <- readBuf h 0 headerWords
  let place s = (,) . fromIntegral <$> bufAt header (3 + 2 * s) <*> (fromIntegral <$> bufAt header (4 + 2 * s))
      wordsOf s width = place s >>= \(at, n) -> readBuf h at (width * n)
      hashed s width = place s >>= \(at, n) -> (`Hashed` (n - 1)) <$> readBuf h at (width * n)
  Earlier <$> zipWithM wordsOf [2 ..] [1, 4, 6, 12, 4, 8, 9, 16, 20, 13, 12, 11, 15, 3] <*> wordsOf 0 1 <*> (place 1 >>= uncurry (readBytes h))
    <*> hashed 16 2 <*> hashed 19 1

-- | A section by its number, which is at least 2.
sectionOf :: Earlier -> Int -> Buf
sectionOf old s = records old !! (s - 2)

textOf :: Earlier -> Word32 -> IO FastString
textOf old i = do
  from <- bufAt (offsets old) (fromIntegral i)
  to <- bufAt (offsets old) (fromIntegral i + 1)
  mkFastStringByteString <$> bytesFrom (bytes old) (fromIntegral from) (fromIntegral to)

-- | The rows of a section but the first, which stands for nothing.
rows :: Earlier -> Int -> Int -> (Int -> IO a) -> IO [a]
rows old s width f = bufLen b >>= \n -> forM [1 .. n `quot` width - 1] (f . (width *))
  where b = sectionOf old s

-- | The ids of its units, and what GHC calls them.
earlierUnits :: Earlier -> IO [(FastString, FastString)]
earlierUnits old = rows old 4 6 $ \at -> (,) <$> text at <*> text (at + 5)
  where text k = bufAt (sectionOf old 4) k >>= textOf old

-- | Its modules, whose numbers start at 1.
earlierModules :: Earlier -> IO [Module]
earlierModules old = do
  units <- map (RealUnit . Definite . UnitId . snd) <$> earlierUnits old
  let table = IntMap.fromList (zip [1 ..] units)
  rows old 5 12 $ \at -> do
    name <- bufAt (sectionOf old 5) at >>= textOf old
    unit <- bufAt (sectionOf old 5) (at + 1)
    pure (mkModule (table IntMap.! fromIntegral unit) (mkModuleNameFS name))

-- | The numbers of the modules that have equations of open families or instances of data families.
familyModules :: Earlier -> IO [Int]
familyModules old = rows old 13 11 (\at -> fromIntegral <$> bufAt (sectionOf old 13) (at + 9))

-- | The number of a string, or 0.
findString :: Earlier -> FastString -> IO Word32
findString old s = hashName text >>= go . start
  where
    text = bytesFS s
    Hashed slots mask = strings old
    start h = (h, fromIntegral h .&. mask)
    go (!h, !i) = do
      found <- bufAt slots (2 * i)
      hash <- bufAt slots (2 * i + 1)
      if found == 0 then pure 0 else do
        same <- if hash /= h then pure False else do
          from <- bufAt (offsets old) (fromIntegral found)
          to <- bufAt (offsets old) (fromIntegral found + 1)
          (== text) <$> bytesFrom (bytes old) (fromIntegral from) (fromIntegral to)
        if same then pure found else go (h, (i + 1) .&. mask)

-- | The number of an entity, or 0: by its name, its name in object code if that is another one or else 0, its namespace, and its module.
findEntity :: Earlier -> Word32 -> Word32 -> Word32 -> Word32 -> IO Word32
findEntity old name symbol space home = go (fromIntegral (mix name home) .&. mask)
  where
    ents = sectionOf old 7
    Hashed slots mask = entities old
    go !i = do
      found <- bufAt slots i
      if found == 0 then pure 0 else do
        let at = 8 * fromIntegral found
        name' <- bufAt ents at
        kind <- bufAt ents (at + 1)
        home' <- bufAt ents (at + 2)
        symbol' <- bufAt ents (at + 7)
        if name' == name && home' == home && symbol' == symbol && (kind `shiftR` 8) .&. 0xff == space then pure found else go ((i + 1) .&. mask)

-- | `fhc.db.mix`
mix :: Word32 -> Word32 -> Word32
mix a b = fromIntegral (h `xor` (h `shiftR` 32))
  where h = (fromIntegral a .|. (fromIntegral b `shiftL` 32)) * 0x9E3779B97F4A7C15 :: Word64

-- | `fhc.lex.hash_name`
hashName :: B.ByteString -> IO Word32
hashName s = B.unsafeUseAsCStringLen s $ \(p, n) -> do
  let go !i !h
        | i + 8 <= n = do
            x <- peek (castPtr (p `plusPtr` i)) :: IO Word64
            let !h' = (h `xor` x) * 0xFF51AFD7ED558CCD
            go (i + 8) (h' `xor` (h' `shiftR` 32))
        | otherwise = do
            t <- rest i 0
            let !k = (h `xor` t `xor` (fromIntegral n `shiftL` 56)) * 0xC4CEB9FE1A85EC53
            pure (fromIntegral (k `xor` (k `shiftR` 32)))
      rest :: Int -> Word64 -> IO Word64
      rest !i !t
        | i < n = (peek (castPtr (p `plusPtr` i)) :: IO Word8) >>= \b -> rest (i + 1) ((t `shiftL` 8) .|. fromIntegral b)
        | otherwise = pure t
  go 0 (0x9E3779B97F4A7C15 :: Word64)
