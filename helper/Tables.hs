{-# LANGUAGE BangPatterns #-}
-- | Growing arrays of 32-bit words, and the tables that store equal strings, lists and types once.
module Tables
  ( Buf, newBuf, readBuf, bufLen, bufPush, bufPushAll, bufAt, bufSet, bufWrite
  , Words, newWords, wordsWith, wordsBuf, putList
  , Types, newTypes, typesWith, typesBuf, putType
  , Bytes, newBytes, readBytes, putBytes, bytesFrom, bytesLen, bytesWrite
  ) where

import Control.Monad
import Data.Bits
import Data.IORef
import Data.Word
import Foreign.Marshal.Alloc
import Foreign.Marshal.Utils
import Foreign.Ptr
import Foreign.Storable
import System.IO
import qualified Data.ByteString as B
import qualified Data.ByteString.Unsafe as B
import GHC.Data.FastMutInt

-- | An array that doubles when it fills up. Its memory lives as long as the process.
data Buf = Buf !(IORef (Ptr Word32)) !FastMutInt !FastMutInt

newBuf :: IO Buf
newBuf = do
  p <- mallocBytes (4 * 1024)
  Buf <$> newIORef p <*> newFastMutInt 0 <*> newFastMutInt 1024

-- | An array with @count@ words of a file, from the byte @from@ on.
readBuf :: Handle -> Int -> Int -> IO Buf
readBuf h from n = do
  let cap = n + n `quot` 4 + 1024
  p <- mallocBytes (4 * cap)
  hSeek h AbsoluteSeek (fromIntegral from)
  got <- hGetBuf h p (4 * n)
  when (got /= 4 * n) $ ioError (userError "the earlier database is too short")
  Buf <$> newIORef p <*> newFastMutInt n <*> newFastMutInt cap

bufLen :: Buf -> IO Int
bufLen (Buf _ n _) = readFastMutInt n
{-# INLINE bufLen #-}

room :: Buf -> Int -> IO (Ptr Word32)
room (Buf r _ c) need = do
  cap <- readFastMutInt c
  p <- readIORef r
  if need <= cap then pure p else do
    let cap' = max need (cap * 2)
    q <- reallocBytes p (4 * cap')
    writeIORef r q
    writeFastMutInt c cap'
    pure q
{-# INLINE room #-}

bufPush :: Buf -> Word32 -> IO ()
bufPush b@(Buf _ n _) !x = do
  i <- readFastMutInt n
  p <- room b (i + 1)
  pokeElemOff p i x
  writeFastMutInt n (i + 1)
{-# INLINE bufPush #-}

bufPushAll :: Buf -> [Word32] -> IO ()
bufPushAll b = mapM_ (bufPush b)

bufAt :: Buf -> Int -> IO Word32
bufAt (Buf r _ _) i = readIORef r >>= \p -> peekElemOff p i
{-# INLINE bufAt #-}

bufSet :: Buf -> Int -> Word32 -> IO ()
bufSet (Buf r _ _) i x = readIORef r >>= \p -> pokeElemOff p i x
{-# INLINE bufSet #-}

bufWrite :: Handle -> Buf -> IO ()
bufWrite h (Buf r n _) = do
  p <- readIORef r
  len <- readFastMutInt n
  hPutBuf h p (4 * len)

mix :: Word64 -> Word32 -> Word64
mix h x = (h `xor` fromIntegral x) * 0xFF51AFD7ED558CCD `rotateL` 29
{-# INLINE mix #-}

slotOf :: Word64 -> Int -> Int
slotOf h mask = fromIntegral (h `xor` (h `shiftR` 32)) .&. mask
{-# INLINE slotOf #-}

-- | Open addressing: each slot holds one or two words; the first is 0 when the slot is free.
data Table = Table !(IORef (Ptr Word32)) !FastMutInt !FastMutInt   -- slots, mask, used

newTable :: Int -> Int -> IO Table
newTable width size = do
  p <- callocBytes (4 * width * size)
  Table <$> newIORef p <*> newFastMutInt (size - 1) <*> newFastMutInt 0

-- | Lists of words. Word 0 is unused, so a list never starts at 0.
data Words = Words !Buf !Table

newWords :: IO Words
newWords = do
  b <- newBuf
  bufPush b 0
  Words b <$> newTable 2 (1 `shiftL` 20)

-- | Goes on with an earlier array. Only the lists that types consist of are found again, so that equal types stay the same type; others may
-- get a second copy.
wordsWith :: Buf -> Types -> IO Words
wordsWith b types = do
  n <- (`quot` 4) <$> bufLen (typesBuf types)
  w <- Words b <$> newTable 2 (sizeFor n)
  let field i k = bufAt (typesBuf types) (4 * i + k)
  forM_ [1 .. n - 1] $ \i -> field i 0 >>= \tag -> case tag of
    1 -> do
      len <- field i 3
      when (len /= 0) $ field i 2 >>= \at -> knowList w at len
    5 -> do
      len <- field i 2
      field i 1 >>= \at -> knowList w at (3 * len)
    _ -> pure ()
  pure w

-- | Slots for so many entries: a power of two, less than half full.
sizeFor :: Int -> Int
sizeFor n = until (> 4 * n) (* 2) (1 `shiftL` 20)

-- | Notes where a list is, unless one like it is known.
knowList :: Words -> Word32 -> Word32 -> IO ()
knowList w@(Words b (Table r m u)) at n = do
  h <- hashList b at n
  mask <- readFastMutInt m
  slots <- readIORef r
  let go !i = do
        s <- peekElemOff slots (2 * i)
        if s == 0
          then do
            pokeElemOff slots (2 * i) at
            pokeElemOff slots (2 * i + 1) n
            used <- readFastMutInt u
            writeFastMutInt u (used + 1)
            when (2 * used > mask) (growLists w)
          else do
            k <- peekElemOff slots (2 * i + 1)
            same <- if s == at then pure True else if k == n then sameWords b (fromIntegral s) (fromIntegral at) (fromIntegral n) else pure False
            unless same (go ((i + 1) .&. mask))
  go (slotOf h mask)

hashList :: Buf -> Word32 -> Word32 -> IO Word64
hashList b at n = go 0 (fromIntegral n)
  where
    go !k !h | k == fromIntegral n = pure h
             | otherwise = bufAt b (fromIntegral at + k) >>= go (k + 1) . mix h

wordsBuf :: Words -> Buf
wordsBuf (Words b _) = b

-- | Where a list is stored; 0 for the empty list.
putList :: Words -> [Word32] -> IO Word32
putList _ [] = pure 0
putList w@(Words b (Table r m u)) xs = do
  from <- bufLen b
  bufPushAll b xs
  end <- bufLen b
  let !n = end - from
      !h = foldl mix (fromIntegral n) xs
      Buf _ lenRef _ = b
  mask <- readFastMutInt m
  slots <- readIORef r
  let go !i = do
        s <- peekElemOff slots (2 * i)
        if s == 0
          then do
            pokeElemOff slots (2 * i) (fromIntegral from)
            pokeElemOff slots (2 * i + 1) (fromIntegral n)
            used <- readFastMutInt u
            writeFastMutInt u (used + 1)
            when (2 * used > mask) (growLists w)
            pure (fromIntegral from)
          else do
            k <- peekElemOff slots (2 * i + 1)
            same <- if fromIntegral k == n then sameWords b (fromIntegral s) from n else pure False
            if same
              then writeFastMutInt lenRef from >> pure s
              else go ((i + 1) .&. mask)
  go (slotOf h mask)

sameWords :: Buf -> Int -> Int -> Int -> IO Bool
sameWords b x y n = go 0
  where
    go !i | i == n = pure True
          | otherwise = do
              p <- bufAt b (x + i)
              q <- bufAt b (y + i)
              if p == q then go (i + 1) else pure False

growLists :: Words -> IO ()
growLists (Words b (Table r m _)) = do
  mask <- readFastMutInt m
  old <- readIORef r
  let size = 2 * (mask + 1)
      mask' = size - 1
  new <- callocBytes (8 * size)
  forM_ [0 .. mask] $ \i -> do
    s <- peekElemOff old (2 * i)
    when (s /= 0) $ do
      n <- peekElemOff old (2 * i + 1)
      h <- hashList b s n
      let place !j = do
            t <- peekElemOff new (2 * j)
            if t == 0 then pokeElemOff new (2 * j) s >> pokeElemOff new (2 * j + 1) n
                      else place ((j + 1) .&. mask')
      place (slotOf h mask')
  free old
  writeIORef r new
  writeFastMutInt m mask'

-- | Type nodes, four words each. Node 0 is unused.
data Types = Types !Buf !Table

newTypes :: IO Types
newTypes = do
  b <- newBuf
  bufPushAll b [0, 0, 0, 0]
  Types b <$> newTable 1 (1 `shiftL` 20)

-- | Goes on with earlier nodes. What they mention (`fill_type_flags` in @src/db/index.blood@) is found anew at the end.
typesWith :: Buf -> IO Types
typesWith b = do
  n <- (`quot` 4) <$> bufLen b
  forM_ [1 .. n - 1] $ \i -> bufAt b (4 * i) >>= bufSet b (4 * i) . (.&. 0xff)
  t <- Types b <$> newTable 1 1
  growTo (sizeFor n) t
  pure t

typesBuf :: Types -> Buf
typesBuf (Types b _) = b

putType :: Types -> Word32 -> Word32 -> Word32 -> Word32 -> IO Word32
putType t@(Types b (Table r m u)) !tag !x !y !z = do
  mask <- readFastMutInt m
  slots <- readIORef r
  let !h = hashNode tag x y z
      go !i = do
        s <- peekElemOff slots i
        if s == 0
          then do
            n <- bufLen b
            bufPush b tag >> bufPush b x >> bufPush b y >> bufPush b z
            let !new = fromIntegral (n `quot` 4)
            pokeElemOff slots i new
            used <- readFastMutInt u
            writeFastMutInt u (used + 1)
            when (2 * used > mask) (growTypes t)
            pure new
          else do
            let !at = 4 * fromIntegral s
            t' <- bufAt b at
            x' <- bufAt b (at + 1)
            y' <- bufAt b (at + 2)
            z' <- bufAt b (at + 3)
            if t' == tag && x' == x && y' == y && z' == z then pure s else go ((i + 1) .&. mask)
  go (slotOf h mask)

hashNode :: Word32 -> Word32 -> Word32 -> Word32 -> Word64
hashNode tag x y z = mix (mix (mix (mix 7 tag) x) y) z
{-# INLINE hashNode #-}

growTypes :: Types -> IO ()
growTypes t@(Types _ (Table _ m _)) = readFastMutInt m >>= \mask -> growTo (2 * (mask + 1)) t

growTo :: Int -> Types -> IO ()
growTo size (Types b (Table r m u)) = do
  old <- readIORef r
  free old
  let mask' = size - 1
  new <- callocBytes (4 * size)
  n <- bufLen b
  forM_ [1 .. n `quot` 4 - 1] $ \i -> do
    h <- hashNode <$> bufAt b (4 * i) <*> bufAt b (4 * i + 1) <*> bufAt b (4 * i + 2) <*> bufAt b (4 * i + 3)
    let place !j = do
          s <- peekElemOff new j
          if s == 0 then pokeElemOff new j (fromIntegral i) else place ((j + 1) .&. mask')
    place (slotOf h mask')
  writeIORef r new
  writeFastMutInt m mask'
  writeFastMutInt u (n `quot` 4 - 1)

-- | Text, end to end.
data Bytes = Bytes !(IORef (Ptr Word8)) !FastMutInt !FastMutInt

newBytes :: IO Bytes
newBytes = do
  p <- mallocBytes 65536
  Bytes <$> newIORef p <*> newFastMutInt 0 <*> newFastMutInt 65536

-- | An array with some bytes of a file, from the byte @from@ on.
readBytes :: Handle -> Int -> Int -> IO Bytes
readBytes h from n = do
  let cap = n + n `quot` 4 + 65536
  p <- mallocBytes cap
  hSeek h AbsoluteSeek (fromIntegral from)
  got <- hGetBuf h p n
  when (got /= n) $ ioError (userError "the earlier database is too short")
  Bytes <$> newIORef p <*> newFastMutInt n <*> newFastMutInt cap

-- | A copy of the bytes between two places.
bytesFrom :: Bytes -> Int -> Int -> IO B.ByteString
bytesFrom (Bytes r _ _) from to = readIORef r >>= \p -> B.packCStringLen (castPtr p `plusPtr` from, to - from)

bytesLen :: Bytes -> IO Int
bytesLen (Bytes _ n _) = readFastMutInt n

putBytes :: Bytes -> B.ByteString -> IO ()
putBytes (Bytes r n c) s = do
  at <- readFastMutInt n
  cap <- readFastMutInt c
  let end = at + B.length s
  when (end > cap) $ do
    let cap' = max end (cap * 2)
    p <- readIORef r
    q <- reallocBytes p cap'
    writeIORef r q
    writeFastMutInt c cap'
  p <- readIORef r
  B.unsafeUseAsCStringLen s $ \(q, len) -> copyBytes (p `plusPtr` at) (castPtr q :: Ptr Word8) len
  writeFastMutInt n end

bytesWrite :: Handle -> Bytes -> IO ()
bytesWrite h (Bytes r n _) = do
  p <- readIORef r
  len <- readFastMutInt n
  hPutBuf h p len
