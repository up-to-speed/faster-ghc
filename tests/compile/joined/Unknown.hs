-- | Functions of whose code the interface says nothing: they are called through the runtime system
module Unknown where

import Wrap1
import Wrap2
import Wrap3

data Shown = Shown

slow1 :: Shown -> Int -> N1 -> IO ()
slow1 _ _ _ = return ()

slow2 :: Shown -> Int -> N2 -> IO ()
slow2 _ _ _ = return ()

plain :: Shown -> Int -> IO ()
plain _ _ = return ()

many :: Shown -> Int -> Int -> Int -> Int -> N1 -> N2 -> N3 -> IO ()
many _ _ _ _ _ _ _ _ = return ()
