-- | An implication whose evidence is an instance stays after it is solved, so the function has a wrapper with empty bindings.
module SolvedImplications where

import Foreign.Ptr (Ptr)
import Foreign.Storable (peek)
import System.IO.Unsafe (unsafePerformIO)

-- What `p` points to is open while `x` is checked: `Storable` is solved with the constraints of `go`.
later :: (Int -> a -> a) -> a -> Ptr Int -> a
later k z = \ptr ->
  let go p | p == p = z
           | otherwise = let x = unsafePerformIO (peek p) in k x z
  in go ptr

-- Here `x` has everything it needs.
atOnce :: (Int -> a -> a) -> a -> Ptr Int -> a
atOnce k z = \ptr ->
  let go p | p == ptr = z
           | otherwise = let x = unsafePerformIO (peek p) in k x z
  in go ptr
