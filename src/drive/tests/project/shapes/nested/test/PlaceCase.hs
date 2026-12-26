{-# LANGUAGE TemplateHaskell #-}
module PlaceCase (run) where

import Language.Haskell.TH (location, loc_filename, runIO, stringE)

-- | A splice finds its own source from the package's directory, also if that lies in another package's directory.
run :: IO ()
run = putStrLn $(do
  file <- loc_filename <$> location
  text <- runIO (readFile file)
  stringE (file ++ " has " ++ show (length (lines text)) ++ " lines"))
