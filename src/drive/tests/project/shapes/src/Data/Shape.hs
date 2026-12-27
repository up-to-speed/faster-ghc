{-# LANGUAGE CPP #-}
#ifdef SHAPES_NONE
module Data.Shape () where
#error Don't
#else
module Data.Shape (Shape (..), area, names, versionText, extra, limit) where
#if defined(mingw32_HOST_OS)
import Data.Shape.Windows (limit)
#else
import Data.Shape.Limits (limit)
#endif

import qualified Data.Map as Map
import Data.Shape.Internal
import Data.Version (showVersion)
import Paths_shapes (getDataFileName, version)

-- | Every shape's name, from the package's data files.
names :: IO [String]
names = lines <$> (readFile =<< getDataFileName "names.txt")

versionText :: String
versionText = "shapes" ++ " " ++ showVersion version

extra :: Map.Map String Int
extra = Map.fromList [("extra", SHAPES_EXTRA)
#if MIN_VERSION_containers(0,6,0)
  , ("containers", 6)
#endif
#ifdef LOUD
  , ("loud", 1)
#endif
  ]
#endif
