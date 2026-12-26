#!/usr/bin/env -S cabal run -v1
{- project:
with-compiler: ghc
write-ghc-environment-files: always
-}
{- cabal:
build-depends: base
other-modules: Data.Other
main-is: x
scope: private
-}
main = pure ()
