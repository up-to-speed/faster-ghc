{-# LANGUAGE ExistentialQuantification #-}
-- | A record with strict fields whose constructors have a class constraint of their own. When the pattern checker tries such a constructor, it learns something about types, and GHC then tests all other
-- variables again: how many numbers that takes depends on what else is known.
module Mailboxes where

class Out box where
  send :: box msg -> msg -> IO ()

data Mailbox msg = forall box. Out box => Mailbox !(box msg) !Int

data Process msg = Process { task :: !Int, mailbox :: !(Mailbox msg) }

data Node = Node
  { name :: !String
  , peers :: !(Mailbox Int)
  , events :: !(Maybe (Process Bool))
  , chain :: !(Process String)
  , limit :: !Int
  }

setName :: String -> Node -> Node
setName x n = n { name = x }

setLimit :: Int -> Node -> Node
setLimit x n = n { limit = x }

older :: Node -> Node -> Bool
older (Node _ _ _ _ a) (Node _ _ _ _ b) = a < b

newest :: Node -> Node -> Node -> Int
newest Node { limit = a } Node { limit = b } Node { limit = c, name = [] } = a + b + c
newest Node { limit = a } _ _ = a

both :: Node -> Node -> (Int, Int)
both (Node _ (Mailbox _ a) _ _ _) (Node _ _ _ (Process b (Mailbox _ c)) _) = (a + b, c)

busy :: Node -> Bool
busy Node { events = Just (Process _ (Mailbox _ n)), limit = l } = n > l
busy Node { chain = Process t _ } = t > 0

tell :: Node -> Node -> IO ()
tell Node { peers = Mailbox box _ } Node { chain = Process t _, name = _ : _ } = send box t
tell a b | limit a > limit b = tell b a
tell _ _ = pure ()

names :: [Node] -> [String]
names ns = [n | Node { name = n, peers = Mailbox _ 3 } <- ns]
