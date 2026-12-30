{-# LANGUAGE CPP                   #-}
{-# LANGUAGE MagicHash ,　DataKinds #-} 
 {-# OPTIONS_GHC -DWORD="ü\252\65 日" -Wno-missing-signatures #-}
{-#	LANGUAGE Unknown, {- a comment -} #-}
-- | White space outside of ASCII. A Mac writes a non-breaking space (U+00A0) when the option key is still down, and GHC takes it for a space everywhere but in
-- @OPTIONS_GHC@: there it replaces each character by one for its kind, so the string below begins with @\STX@. It knows no pragma whose name comes after a tab.
module Spaces where

import Data.List ( sort )

#if defined(WORD)
twice# x = x + x
{-# INLINE twice# #-}
word = WORD
#endif

sorted = let y = 'ä' in sort (y : "b c")
