-- Usage: load near|scattered OBJECT: loads the object once the low addresses are taken, and calls its function.
import Control.Monad (unless, when)
import Data.Maybe (fromMaybe)
import Foreign.C (CInt (..))
import Foreign.Ptr (FunPtr, castPtrToFunPtr)
import GHCi.ObjLink
import System.Environment (getArgs)
import System.Exit (die)

foreign import ccall unsafe "fhc_keep_near" keepNear :: IO CInt
foreign import ccall unsafe "fill" fill :: IO ()
foreign import ccall "dynamic" call :: FunPtr (CInt -> IO CInt) -> CInt -> IO CInt

main :: IO ()
main = do
  [way, object] <- getArgs
  when (way == "near") $ do
    replaced <- keepNear
    when (replaced == 0) $ die "the runtime's mmap wasn't found"
  fill
  initObjLinker RetainCAFs
  loadObj object
  resolved <- resolveObjs
  unless resolved $ die "not resolved"
  parts <- castPtrToFunPtr . fromMaybe (error "no fhc_parts") <$> lookupSymbol "fhc_parts"
  mapM (call parts) [0, 1, 1] >>= print
