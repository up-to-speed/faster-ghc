{-# LANGUAGE RecursiveDo #-}

module MDoInFunAppExpr where

f = print mdo
  return 1
