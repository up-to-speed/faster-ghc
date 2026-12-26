{- cabal:
build-depends: base, directory
-}
{- project:
if impl(ghc >= 9)
  package *
    ghc-options: -fwarn-tabs
  optimization: 2
else
  constraints: directory < 0
import: more.project
-}
main = pure ()
