import Distribution.Simple
import System.Directory (doesFileExist)

main :: IO ()
main = defaultMainWithHooks simpleUserHooks { preBuild = \_ _ -> do
  there <- doesFileExist "notes.txt"
  putStrLn ("own setup: notes " ++ show there)
  return emptyHookedBuildInfo' }
  where emptyHookedBuildInfo' = (Nothing, [])
