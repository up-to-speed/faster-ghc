{-# LANGUAGE BangPatterns, CPP, DeriveFunctor, InstanceSigs, InterruptibleFFI, MagicHash, RankNTypes, ScopedTypeVariables, TypeApplications, UnboxedTuples #-}
{-# OPTIONS_GHC -O1 #-}
-- | Runs Template Haskell for fhc.
--
-- Usage: @splice SOCKET LIBDIR IDLE@
--
-- * SOCKET: the Unix socket to listen on, or a named pipe if the file's name starts with @door-@.
-- * LIBDIR: GHC's library directory.
-- * IDLE: seconds without a client after which the server exits.
--
-- One server runs all splices of a project and stays alive between builds, so the libraries that
-- splices use are loaded once. fhc opens a connection for each module that has splices, says what
-- the module may use, then sends the splices of one declaration group at a time. A splice is a
-- closure of type @Q Exp@, @Q Pat@, @Q Type@ or @Q [Dec]@ in an object file, or a quasi-quoter
-- and its text. The syntax it returns goes back in a compact form. While splices run, the server
-- asks fhc what only the compiler knows, such as what 'reify' returns.
--
-- fhc has two compilers, and the exact one (src/exact) has to make of a splice what GHC makes of it. It sends one splice at a time, as
-- the code of an object file, and gets all of the syntax, pragmas included. Its messages also carry the next free number for
-- new names in both directions, because both sides make names while a splice runs.
module Main (main) where

import Control.Concurrent
import Control.Concurrent.STM
import Control.Exception
import Control.Monad
import Control.Monad.IO.Class
import Data.Bits
import qualified Data.ByteString as B
import qualified Data.ByteString.Char8 as BC
import qualified Data.ByteString.Internal as BI
import qualified Data.ByteString.Unsafe as BU
import Data.Char (chr, ord)
import Data.Dynamic (Dynamic, fromDynamic, toDyn)
import Data.Foldable (toList)
import Data.Int (Int64)
import Data.IORef
import qualified Data.IntMap.Strict as IntMap
import Data.List (intercalate, isPrefixOf, isSuffixOf, sort)
import qualified Data.Map.Strict as Map
import Data.Maybe (mapMaybe)
import Data.Proxy (Proxy (..))
import Data.Ratio (denominator, numerator)
import qualified Data.Set as Set
import Data.Typeable (TypeRep, Typeable, typeOf, typeRep)
import Data.Unique (Unique, newUnique)
import Data.Word
import Foreign hiding (void)
import Foreign.C
import qualified GHC.Foreign as Encoded (withCStringLen)
import GHC.IO.Encoding (getFileSystemEncoding)
import GHC.Conc (getNumProcessors)
import GHC.Exts (Any, addrToAny#, isTrue#, reallyUnsafePtrEquality#)
import GHC.Ptr (Ptr (..))
import GHC.RTS.Flags (GCFlags (..), getGCFlags)
import System.Directory
import System.Environment (getArgs)
import System.IO
import System.IO.Unsafe (unsafeInterleaveIO, unsafePerformIO)
import System.Mem (performMajorGC)
import System.Posix.DynamicLinker (RTLDFlags (..), dlopen, undl)
import System.Posix.Env (getEnvironment, setEnvironment)
import System.Posix.Internals (withFilePath)
import System.Posix.Files (createNamedPipe, fileSize, getFdStatus, setFdSize)
import System.Posix.IO (OpenFileFlags (..), OpenMode (..), closeFd, defaultFileFlags, dup, dupTo, fdToHandle, fdReadBuf, fdWriteBuf, openFd, stdError, stdOutput)
import System.Posix.Process (exitImmediately, getProcessID)
import System.Posix.Types (COff (..), CSsize (..), Fd (..))
import System.Exit (ExitCode (..))
import System.FilePath (takeDirectory, takeFileName, (<.>), (</>))
import System.Timeout (timeout)
import Unsafe.Coerce (unsafeCoerce)

import GHCi.ObjLink hiding (loadDLL)
import Language.Haskell.TH hiding (Code)
import Language.Haskell.TH.Quote (QuasiQuoter (..))
import Language.Haskell.TH.Syntax hiding (Code)

import GHC (getSession, runGhc)
import GHC.Desugar (AnnotationWrapper (..))
import GHC.Data.Bag (bagToList)
import GHC.Data.FastString (fsLit, unpackFS)
import GHC.Data.IOEnv (IOEnv, IOEnvFailure (..), getEnv)
import GHC.Driver.Env.Types (HscEnv)
import GHC.Tc.Types (Env (..), TcGblEnv, TcLclEnv (..))
#if __GLASGOW_HASKELL__ >= 910
import GHC.Tc.Types.LclEnv (tcl_errs)
#endif
import GHC.Tc.Utils.Monad (initTc)
import GHC.Serialized (deserializeWithData, fromSerialized, serializeWithData, toSerialized)
import GHC.Types.Error
import GHC.Types.SourceFile (HscSource (..))
import GHC.Types.SrcLoc
import GHC.Unit.Types (mkModule, stringToUnit)
import GHC.Unit.Module (mkModuleName)
import GHC.Utils.Binary (openBinMem, unsafeUnpackBinBuffer, withBinBuffer)
import qualified GHC.Utils.Binary as Binary
import GHC.Utils.Binary.Typeable ()
import GHC.Utils.Outputable (defaultSDocContext, renderWithContext)
import GHC.Utils.Error (formatBulleted)

-- ---------------------------------------------------------------------------------------------
-- Clients

foreign import ccall unsafe "socket" c_socket :: CInt -> CInt -> CInt -> IO CInt
foreign import ccall unsafe "bind" c_bind :: CInt -> Ptr () -> CUInt -> IO CInt
foreign import ccall unsafe "listen" c_listen :: CInt -> CInt -> IO CInt
foreign import ccall interruptible "accept" c_accept :: CInt -> Ptr () -> Ptr () -> IO CInt
foreign import ccall unsafe "recv" c_recv :: CInt -> Ptr () -> CSize -> CInt -> IO CSsize
foreign import ccall interruptible "read" c_read :: CInt -> Ptr () -> CSize -> IO CSsize
foreign import ccall unsafe "pread" c_pread :: CInt -> Ptr Word8 -> CSize -> COff -> IO CSsize
foreign import ccall interruptible "poll" c_poll :: Ptr () -> CULong -> CInt -> IO CInt

-- | A connection: what comes from the client, and what goes to it. A socket is both.
data Line = Line { from, to :: !Fd }

hangUp :: Line -> IO ()
hangUp (Line a b) = ignoringIO (closeFd a) >> unless (a == b) (ignoringIO (closeFd b))

-- | Listen at a path. The result waits for a client for so many microseconds, and gives what completes the connection. That can take a while, so it is for the client's own thread.
listenAt :: FilePath -> IO (Int -> IO (Maybe (IO Line)))
listenAt path
  | "door-" `isPrefixOf` takeFileName path = listenAtDoor path
  | otherwise = do
      listener <- listenOn path
      let accepted = throwErrnoIfMinus1Retry "accept" (c_accept listener nullPtr nullPtr)
      pure (\within -> fmap (\fd -> pure (Line (Fd fd) (Fd fd))) <$> timeout within accepted)

-- The address that `bind` takes has room for the 103 bytes of a path that fhc allows and a zero.
listenOn :: FilePath -> IO CInt
listenOn path = do
  encoding <- getFileSystemEncoding
  Encoded.withCStringLen encoding path $ \(name, size) -> allocaBytes 110 $ \p -> do
    when (size > 103) $ ioError (userError ("too long for a socket: " ++ path))
    fd <- throwErrnoIfMinus1 "socket" (c_socket 1 1 0)
    fillBytes p 0 110
#if defined(darwin_HOST_OS)
    pokeByteOff p 0 (fromIntegral (2 + size + 1) :: Word8)
    pokeByteOff p 1 (1 :: Word8)
#else
    pokeByteOff p 0 (1 :: Word16)
#endif
    copyBytes (p `plusPtr` 2) name size
    _ <- throwErrnoIfMinus1 "bind" (c_bind fd p (fromIntegral (2 + size + 1)))
    _ <- throwErrnoIfMinus1 "listen" (c_listen fd 128)
    pure fd

-- | Listen at a named pipe, where no program can listen at a socket. `src/th/line.blood` says what clients do.
listenAtDoor :: FilePath -> IO (Int -> IO (Maybe (IO Line)))
listenAtDoor path = do
  -- Pipes of a server that had no time to tidy up
  let (folder, name) = (takeDirectory path, takeFileName path)
      isLeft f = (name ++ ".") `isPrefixOf` f && (".to" `isSuffixOf` f || ".from" `isSuffixOf` f)
  listDirectory folder >>= mapM_ (\f -> when (isLeft f) (ignoringIO (removeFile (folder </> f))))
  createNamedPipe path 0o600
  -- It is open for writing here, too. So it doesn't end when no client has it open.
  door <- openFd path ReadWrite defaultFileFlags {cloexec = True}
  unread <- newIORef B.empty
  let next = do
        bytes <- readIORef unread
        case B.elemIndex 10 bytes of
          Just end -> BC.unpack (B.take end bytes) <$ writeIORef unread (B.drop (end + 1) bytes)
          -- What has been read mustn't get lost when the time is up.
          Nothing -> mask_ (some door >>= \more -> modifyIORef' unread (<> more)) >> next
  pure (\within -> fmap (pipesFor path) <$> timeout within next)
  where
    some (Fd fd) = allocaBytes 512 $ \p -> do
      n <- c_read fd p 512
      e <- getErrno
      if n >= 0 then BC.packCStringLen (castPtr p, fromIntegral n) else if e == eINTR then pure B.empty else throwErrno "read"

-- | Make the two pipes with a client's name, and wait until it uses them.
pipesFor :: FilePath -> String -> IO Line
pipesFor path name = do
  unless (not (null name) && length name < 100 && all (`elem` "-0123456789") name) $ ioError (userError "a client without a name")
  let from' = path ++ "." ++ name ++ ".from"
      to' = path ++ "." ++ name ++ ".to"
      open file how = openFd file how defaultFileFlags {cloexec = True}
  flip finally (mapM_ (ignoringIO . removeFile) [to', from']) $ do
    createNamedPipe from' 0o600
    createNamedPipe to' 0o600
    -- Open for both directions, a pipe doesn't wait for the other side. The client can open the second one as soon as this has both.
    bracket (open from' ReadWrite) closeFd $ \_ -> bracket (open to' ReadWrite) closeFd $ \first -> do
      -- macOS doesn't wake a `poll` for a message that fills the pipe at once. One that begins afterwards sees it, so there are many short ones.
      let awaitUse turns = do
            came <- polled first 1
            when (came .&. 1 == 0) $
              if turns == 0 then ioError (userError "a client asked for a connection and didn't use it") else awaitUse (turns - 1)
      awaitUse (20000 :: Int)
      -- The client has both open now. Open for one direction, they tell when it hangs up.
      back <- open from' WriteOnly
      there <- open to' ReadOnly `onException` closeFd back
      pure (Line there back)

-- | What `poll` says about a file within some milliseconds: 1 for something to read, 16 if nobody can write to it any more.
polled :: Fd -> CInt -> IO CShort
polled (Fd fd) most = allocaBytes 8 $ \p -> do
  pokeByteOff p 0 fd
  pokeByteOff p 4 (1 :: CShort)
  pokeByteOff p 6 (0 :: CShort)
  n <- c_poll p 1 most
  if n > 0 then peekByteOff p 6 else pure 0

main :: IO ()
main = do
  [socket, libdir, idle] <- getArgs
  -- Bind before anything slow, so that a client can connect at once and wait.
  _ <- try (removeFile socket) :: IO (Either IOException ())
  next <- listenAt socket
  cores <- getNumProcessors
  setNumCapabilities (max 1 (min 8 cores))
  diary <- dup stdError >>= fdToHandle
  hSetBuffering diary LineBuffering
  -- Temporary files are beside the socket. This process outlives the shell that started it, and a shell of nix takes its own folder for them with it.
  let folder = takeDirectory socket
  heard <- capture folder
#if defined(darwin_HOST_OS)
  _ <- c_keepNear
#endif
  initObjLinker RetainCAFs
  shared <- newShared libdir folder heard
  -- What the last server needed, before anything asks for it.
  let notes' = socket ++ ".libraries"
  before <- B.readFile notes' `catch` \e -> const (pure B.empty) (e :: IOException)
  writeIORef (noted shared) before
  _ <- forkIO (mapM_ (ignoringIO . openLibrary shared . BC.unpack) (BC.lines before))
  -- About 20 edits of a module that all of Cubix needs. On a small machine it is less: half of what data may take, `-M`, which is in blocks of 4 kB.
  enough <- (\most -> if most == 0 then 1000000000 else min 1000000000 (2048 * toInteger most)) . maxHeapSize <$> getGCFlags
  busy <- newTVarIO (0 :: Int)
  clients <- newTVarIO (0 :: Int)
  _ <- forkIO (watch shared)
  let serve = do
        came <- next (read idle * 1000000)
        case came of
          Just come -> do
            begin come
            grown <- readIORef (leaked shared)
            unless (grown > enough) serve
          Nothing -> readTVarIO busy >>= \n -> when (n > 0) serve
      -- Who has connected before the socket was removed doesn't look for another server.
      rest = next 20000 >>= mapM_ (\come -> begin come >> rest)
      begin come = do
        atomically (modifyTVar' busy (+ 1) >> modifyTVar' clients (+ 1))
        forkOwn (bracket come hangUp (client shared)) $ \end -> do
          either (ignoringIO . hPutStrLn diary . displayException) pure end
          atomically (modifyTVar' busy (subtract 1))
          n <- readTVarIO busy
          -- Nobody is waiting: a good time to tidy up, unless somebody comes back at once.
          when (n == 0) $ void $ forkIO $ do
            ignoringIO (remember shared notes')
            before' <- readTVarIO clients
            threadDelay 300000
            now <- readTVarIO clients
            when (now == before') performMajorGC
      -- GHC's runtime system tells the main thread when memory runs out, and nobody else.
      wait over = takeMVar over `catch` \e -> do
        unless (e == HeapOverflow) (throwIO e)
        -- What was used is given back only when the process ends, so let that be soon.
        atomicModifyIORef' (leaked shared) (\n -> (n + enough, ()))
        now <- readTVarIO (serving shared)
        forM_ (Map.keys now) $ \thread -> forkIO (throwTo thread HeapOverflow)
        wait over
  served <- newEmptyMVar
  -- `rest` can't be an action of `finally`: there, exceptions wait, and the one that `timeout` sends wouldn't end `accept`.
  _ <- forkFinally ((try serve :: IO (Either SomeException ())) >> ignoringIO (removeFile socket) >> rest) (\_ -> putMVar served ())
  wait served
  -- A new client starts a new server; the ones still here are served to the end.
  atomically (readTVar busy >>= check . (== 0))
  exitImmediately ExitSuccess

#if defined(darwin_HOST_OS)
-- | Make GHC's linker keep the parts of an object file near each other: `Near.c`.
foreign import ccall unsafe "fhc_keep_near" c_keepNear :: IO CInt
foreign import ccall unsafe "fhc_near_used" c_nearUsed :: IO CSize
#endif

-- | As `forkFinally`, in a thread of the operating system that does nothing else, which can have a directory of its own.
forkOwn :: IO a -> (Either SomeException a -> IO ()) -> IO ()
forkOwn act end = void $ mask $ \restore -> forkOS (try (restore act) >>= end)

ignoringIO :: IO () -> IO ()
ignoringIO act = act `catch` \e -> const (pure ()) (e :: IOException)

-- | Read one message: four bytes of length, then the message.
receive :: Fd -> IO (Maybe B.ByteString)
receive fd = do
  size <- exactly 4
  case size of
    Nothing -> pure Nothing
    Just s -> exactly (foldr (\b n -> n * 256 + fromIntegral b) 0 (B.unpack s))
  where
    exactly n = do
      done <- newIORef True
      bytes <- BI.create n $ \p ->
        let go i
              | i >= n = pure ()
              | otherwise = do
                  k <- fdReadBuf fd (p `plusPtr` i) (fromIntegral (n - i))
                  if k == 0 then writeIORef done False else go (i + fromIntegral k)
        in go 0
      ok <- readIORef done
      pure (if ok then Just bytes else Nothing)

-- | Send what `Out` holds, with its length in front.
send :: Fd -> Out -> IO ()
send fd o = do
  n <- peek (used o)
  p <- peek (start o)
  pokeByteOff p 0 (fromIntegral (n - 4) :: Word32)
  let go i
        | i >= n = pure ()
        | otherwise = do
            k <- fdWriteBuf fd (p `plusPtr` i) (fromIntegral (n - i))
            go (i + fromIntegral k)
  go 0

-- | Serve one connection, which belongs to one module.
client :: Shared -> Line -> IO ()
client shared line = go Nothing
  where
    go conn = do
      message <- receive (from line)
      forM_ message $ \bytes -> do
        i <- newIORef Map.empty >>= \ms -> input ms id bytes
        verb <- runGet word8 i
        case (verb, conn) of
          (1, _) -> runGet (opening shared line) i >>= begun
          (2, Just c) -> do
            batch <- runGet getBatch i
            answering c (runBatch c batch)
            go conn
          (3, Just c) -> answering c (finishing c) >> go conn
          (4, _) -> exitImmediately ExitSuccess
          (5, _) -> runGet (openingExactly shared line) i >>= begun
          (6, Just c) -> do
            one <- runGet getOne i
            answering c (runOne c one)
            go conn
          (7, Just c) -> do
            left <- runGet getLeft i
            answering c (runLeft c left)
            go conn
          (8, Just c) -> do
            (next, n) <- runGet ((,) <$> eight <*> word) i
            writeIORef (uniques c) next
            answering c (\o -> readIORef (lastMade c) >>= \made -> string (made n) o)
            go conn
          _ -> pure ()
    begun c = go (Just c) `finally` (readIORef (temps c) >>= mapM_ (ignoringIO . removeFile))
    answering c act = do
      o <- output (exact c)
      number 1 o
      when (exact c) (fixed 0 o)
      -- What splices printed. Several modules may run splices at once; then any of them may
      -- pass on the text.
      (t, e) <- hearing (apart c) (stdouts (common c)) $ do
        watched shared line (act o)
        drain (stdouts (common c))
      when (exact c) $ do
        p <- peek (start o)
        readIORef (uniques c) >>= pokeByteOff p 5
      if apart c then bytesOf t o >> bytesOf e o else do
        bytesOf (t <> e) o
        when (exact c) (bytesOf B.empty o)
      send (to line) o
      when (exact c) (writeIORef (temps c) [])
      release o

-- | Stop splices whose client has hung up. While they run it sends nothing but answers.
watch :: Shared -> IO ()
watch s = go Map.empty
  where
    go gone = do
      -- Between builds this process waits for minutes, and then it shouldn't wake up at all.
      atomically (readTVar (serving s) >>= check . not . Map.null)
      threadDelay 1000000
      now <- readTVarIO (serving s)
      left <- filterM (hasHungUp . fst . snd) (Map.toList now)
      let still = [n | (_, (_, n)) <- left, Map.member n gone]
      -- Code that never allocates can't be interrupted.
      when (any (> 10) (Map.elems (Map.restrictKeys gone (Set.fromList still)))) (exitImmediately (ExitFailure 1))
      forM_ left $ \(thread, _) -> forkIO (throwTo thread ThreadKilled)
      go (Map.fromList [(n, 1 + Map.findWithDefault (0 :: Int) n gone) | (_, (_, n)) <- left])
    hasHungUp (Line a@(Fd fd) b)
      | a == b = (== 0) <$> allocaBytes 1 (\p -> c_recv fd p 1 (msgPeek .|. msgDontWait))
      | otherwise = (\r -> r .&. 16 /= 0) <$> polled a 0
    msgPeek = 2
#if defined(darwin_HOST_OS)
    msgDontWait = 0x80
#else
    msgDontWait = 0x40
#endif

-- | Let `watch` stop this if the client hangs up.
watched :: Shared -> Line -> IO a -> IO a
watched s line act = do
  me <- myThreadId
  n <- newUnique
  bracket_
    (atomically (modifyTVar' (serving s) (Map.insert me (line, n))))
    (atomically (modifyTVar' (serving s) (Map.delete me)))
    act

-- ---------------------------------------------------------------------------------------------
-- What all connections share

data Shared = Shared
  { linker :: MVar Linked
  , told :: IORef (Set.Set B.ByteString)
    -- ^ The symbols of libraries that the linker knows from `tell`. Who changes this has `linker`.
  , libraries :: IORef (Map.Map FilePath Library)
    -- ^ The libraries in memory, by path. They stay.
  , opener :: MVar ()
    -- ^ Held while a library is opened.
  , noted :: IORef B.ByteString
    -- ^ What `remember` wrote last.
  , compiler :: HscEnv
    -- ^ GHC's own state, made when something asks for it.
  , whereabouts :: Turn FilePath
    -- ^ The process's current directory.
  , environment :: Turn [(String, String)]
  , stdouts :: Captured
  , serving :: TVar (Map.Map ThreadId (Line, Unique))
    -- ^ Threads that run splices, and the batch each is at.
  , lists :: IORef (Map.Map Word64 Table)
    -- ^ Libraries by the hash fhc gives their list.
  , leaked :: IORef Integer
    -- ^ Bytes that stay in memory for nothing: object code that was replaced, or what a splice used that never stopped.
  , written :: IORef Int
    -- ^ How many names for object files and temporary files there have been.
  , filesIn :: FilePath
    -- ^ The folder where these files are.
  }

-- | Something that there is only once in the process: what it is now, and how many splices rely on that; -1 while it changes.
type Turn a = TVar (a, Int)

newShared :: FilePath -> FilePath -> Captured -> IO Shared
newShared libdir folder heard = do
  linked <- newMVar (Linked Map.empty 0 Nothing)
  symbols <- newIORef Set.empty
  opened <- newIORef Map.empty
  free' <- newMVar ()
  blank <- newIORef B.empty
  env <- unsafeInterleaveIO (runGhc (Just libdir) getSession)
  dir <- getCurrentDirectory
  vars <- getEnvironment
  at <- newTVarIO (dir, 0)
  with <- newTVarIO (vars, 0)
  Shared linked symbols opened free' blank env at with heard <$> newTVarIO Map.empty <*> newIORef Map.empty <*> newIORef 0 <*> newIORef 0 <*> pure folder

-- | Make something what a splice needs, and keep it so until `leave`. Splices that need the same rely on it at the same time; others wait.
enter :: Eq a => Turn a -> (a -> IO ()) -> a -> IO ()
enter turn set wanted = do
  change <- atomically $ do
    (now, n) <- readTVar turn
    if n >= 0 && now == wanted then False <$ writeTVar turn (now, n + 1)
    else if n == 0 then True <$ writeTVar turn (now, -1)
    else retry
  when change $ do
    r <- try (set wanted) :: IO (Either IOException ())
    atomically (writeTVar turn (wanted, 1))
    either throwIO pure r `onException` leave turn

leave :: Turn a -> IO ()
leave turn = atomically (modifyTVar' turn (fmap (subtract 1)))

-- | Give this thread of the operating system a current directory of its own. The processes that it starts have it, too, but not other threads. Whether that works.
ownDirectory :: FilePath -> IO Bool
#if defined(darwin_HOST_OS)
ownDirectory dir = (== 0) <$> withFilePath dir c_pthread_chdir_np

foreign import ccall unsafe "pthread_chdir_np" c_pthread_chdir_np :: CString -> IO CInt
#elif defined(linux_HOST_OS)
ownDirectory dir = do
  -- `CLONE_FS`: from here on this thread shares its directory with no other. Some containers forbid that.
  r <- c_unshare 0x200
  if r /= 0 then pure False else (== 0) <$> withFilePath dir c_chdir

foreign import ccall unsafe "unshare" c_unshare :: CInt -> IO CInt
foreign import ccall unsafe "chdir" c_chdir :: CString -> IO CInt
#else
ownDirectory _ = pure False
#endif

-- | Standard output of the process goes to a file without a name, for what splices print, and so
-- does standard error, unless a client wants it apart: then it goes to the second file.
data Captured = Captured
  { both :: Fd
  , errors :: Fd
  , heard :: MVar (COff, COff)
    -- ^ How much of each file `drain` has read.
  , parted :: Turn Bool
    -- ^ Whether standard error goes to the second file. macOS closes a descriptor before it stands
    -- for another file, and a splice that printed at that moment would fail.
  }

capture :: FilePath -> IO Captured
capture dir = do
  let nameless = do
        (file, h) <- openBinaryTempFile dir "splice.out"
        hClose h
        openFd file ReadWrite defaultFileFlags {append = True} <* removeFile file
  one <- nameless
  other <- nameless
  _ <- dupTo one stdOutput
  -- Messages of the runtime linker go there too.
  _ <- dupTo one stdError
  hSetBuffering stdout LineBuffering
  Captured one other <$> newMVar (0, 0) <*> newTVarIO (False, 0)

-- | Run splices while standard error goes where their client wants it. Clients that want it elsewhere wait. The last one empties the files.
hearing :: Bool -> Captured -> IO a -> IO a
hearing wanted c = bracket_ (enter (parted c) (\b -> void (dupTo (if b then errors c else both c) stdError)) wanted) $ do
  alone <- atomically $ do
    (now, n) <- readTVar (parted c)
    writeTVar (parted c) (now, if n == 1 then -1 else n - 1)
    pure (n == 1)
  when alone $ modifyMVar_ (heard c) (\(n, m) -> (,) <$> emptied n (both c) <*> emptied m (errors c)) `finally` atomically (modifyTVar' (parted c) (fmap (const 0)))
  where
    emptied n fd = do
      size <- fileSize <$> getFdStatus fd
      if n == 0 || size > n then pure n else 0 <$ setFdSize fd 0

-- | Everything printed since the last time, and what went to the second file.
drain :: Captured -> IO (B.ByteString, B.ByteString)
drain c = modifyMVar (heard c) $ \(n, m) -> do
  hFlush stdout
  hFlush stderr
  (t, n') <- since n (both c)
  (e, m') <- since m (errors c)
  pure ((n', m'), (t, e))
  where
    since n fd = do
      size <- fileSize <$> getFdStatus fd
      if size <= n then pure (B.empty, n) else do
        text <- BI.createAndTrim (fromIntegral (size - n)) $ \p ->
          fromIntegral <$> throwErrnoIfMinus1Retry "pread" (c_pread (fromIntegral fd) p (fromIntegral (size - n)) n)
        pure (text, n + fromIntegral (B.length text))

-- ---------------------------------------------------------------------------------------------
-- Loading code

-- | A file with code: a library, or the object file of a home module.
data Code = Code
  { prefix :: B.ByteString
    -- ^ What its symbols start with: @containerszm0zi6zi8_@ for a library, @main_Foo_@ for a
    -- module.
  , path :: FilePath
  , stamp :: Word64
    -- ^ Differs when an object file does. A library doesn't change while a server is there that has opened it. It has 0 if it never does.
  , isLibrary :: Bool
    -- ^ Not one of the project's modules. A library without a prefix has the project's C code.
  }

-- | Code by its prefix.
type Table = Map.Map B.ByteString Code

data Linked = Linked
  { objects :: Map.Map FilePath Object
  , loads :: !Int
    -- ^ How many times an object was loaded.
  , foreignCode :: Maybe FilePath
    -- ^ The library with the project's C code that objects were bound to.
  }

-- | An object file in memory.
data Object = Object
  { load :: !Int
    -- ^ Tells it from other versions of the same file.
  , defines :: B.ByteString
    -- ^ What its symbols start with.
  , version :: Word64
  , uses :: [B.ByteString]
    -- ^ The code it refers to, by prefix.
  , linkedTo :: [(FilePath, Int)]
    -- ^ The versions of other objects that its references were bound to.
  , footprint :: !Integer
    -- ^ How many bytes it takes in memory.
  }

-- | Load what `symbols` and the file `batch` need and then the file, if there is one. Objects that
-- changed are loaded again, and so are the ones that were bound to them. `next` runs before anyone else can load code; without its
-- result something couldn't be linked.
loadCode :: Conn -> Table -> FilePath -> [B.ByteString] -> IO a -> IO (Maybe a)
loadCode c table batch symbols next = do
  before <- objects <$> readMVar (linker s)
  let owner = Map.elems . owners table
      -- What an object refers to: known if it is loaded, otherwise read from the file.
      usesOf code
        | Just o <- Map.lookup (path code) before, version o == stamp code =
            pure ([u | p <- uses o, Just u <- [Map.lookup p table]], [])
        | otherwise = (\names -> (owner names, names)) <$> undefinedSymbols (path code)
      reach seen [] = pure seen
      reach seen (code : more)
        | Map.member (path code) seen = reach seen more
        | isLibrary code = reach (Map.insert (path code) (code, [], []) seen) more
        | otherwise = do
            code' <- arrived c code
            (us, names) <- usesOf code'
            reach (Map.insert (path code) (code', us, names) seen) (us ++ more)
  roots <- if null batch then pure [] else undefinedSymbols batch
  (libs, objs) <- Map.partition (\(code, _, _) -> isLibrary code) <$> reach Map.empty (owner (roots ++ symbols))
  modifyIORef' (ran c) (Set.union (Set.fromList [prefix code | (code, _, _) <- Map.elems objs]))
  -- This can take long, so others may use the linker meanwhile.
  let inC = path <$> Map.lookup B.empty table
  mapM_ (openLibrary s) (Map.keys libs ++ toList inC)
  -- Stopped halfway, this would leave objects in memory that nobody knows of.
  modifyMVar (linker s) $ \l -> mask_ $ do
    let loaded = Map.intersection (objects l) objs
        changed = Map.keysSet $ flip Map.filterWithKey loaded $ \p o ->
          Just (version o) /= fmap (\(code, _, _) -> stamp code) (Map.lookup p objs)
            || or [fmap load (Map.lookup q (objects l)) /= Just n | (q, n) <- linkedTo o]
        spread gone
          | Set.null more = gone
          | otherwise = spread (Set.union gone more)
          where more = Map.keysSet (Map.filterWithKey (\p o -> Set.notMember p gone && any ((`Set.member` gone) . fst) (linkedTo o)) loaded)
        -- The modules of a package are objects while it is being built. Afterwards its library has them. And a module's object file can lie elsewhere the next time.
        others = Map.elems libs ++ Map.elems (Map.difference objs (objects l))
        replaced = Map.keysSet (Map.filterWithKey (\p o -> Map.notMember p objs && any (`B.isPrefixOf` defines o) [prefix code | (code, _, _) <- others]) (objects l))
        -- Other C code is in another library, and what was bound to the last one stays so.
        gone | Just new' <- inC, Just old <- foreignCode l, new' /= old = Map.keysSet (objects l)
             | otherwise = spread (Set.union changed replaced)
        kept = Map.withoutKeys (objects l) gone
        new = [(code, us) | (code, us, _) <- Map.elems objs, Map.notMember (path code) kept]
        numbered = zip [loads l ..] new
        loadOf = Map.fromList [(path code, n) | (n, (code, _)) <- numbered] `Map.union` Map.map load kept
        added = Map.fromList
          [ (path code, Object n (prefix code) (stamp code) (map prefix us) [(path u, k) | u <- us, not (isLibrary u), Just k <- [Map.lookup (path u) loadOf]] 0)
          | (n, (code, us)) <- numbered ]
    forM_ (Map.toList (Map.restrictKeys (objects l) gone)) $ \(p, o) -> do
      purgeObj p
      atomicModifyIORef' (leaked s) (\n -> (n + footprint o, ()))
    mapM_ (tell s table) (concat (roots : [names | (_, _, names) <- Map.elems objs]))
    let files = [path code | (code, _) <- new] ++ [batch | not (null batch)]
        -- Objects that can't be linked must go: every later link would fail because of them.
        undo = forM_ files (\p -> try (purgeObj p) :: IO (Either ErrorCall ()))
        now = l {loads = loads l + length new, foreignCode = maybe (foreignCode l) Just inC}
    r <- try $ do
      sizes <- forM files (\p -> (,) p <$> loadSized p)
      ok <- if null files then pure True else resolveObjs
      unless ok (throwIO (ErrorCall "the code of a splice can't be linked"))
      pure (Map.fromList sizes)
    case r of
      Right sizes -> do
        let sized p o = o {footprint = Map.findWithDefault 0 p sizes}
        -- The file that belongs to a batch goes as soon as its splices have run.
        atomicModifyIORef' (leaked s) (\n -> (n + Map.findWithDefault 0 batch sizes, ()))
        (,) now {objects = Map.union (Map.mapWithKey sized added) kept} . Just <$> next
      -- The code already in memory stays usable.
      Left e -> undo >> modifyIORef' (lacking c) ((displayException (e :: ErrorCall)) :) >> pure (now {objects = kept}, Nothing)
  where s = common c

-- | Load an object file. How many bytes it takes in memory.
loadSized :: FilePath -> IO Integer
loadSized p = do
  before <- used'
  loadObj p
  after <- used'
  -- Without a count, twice the file is about right: its sections are copied, and the file stays.
  if after > before then pure (after - before) else (2 *) <$> (getFileSize p `catch` \e -> const (pure 0) (e :: IOException))
  where
#if defined(darwin_HOST_OS)
    used' = fromIntegral <$> c_nearUsed
#else
    used' = pure 0
#endif

-- | Wait for an object file that wasn't there when the module began. The exact compiler says when it is there, and its stamp.
arrived :: Conn -> Code -> IO Code
arrived c code
  | stamp code /= 0 = pure code
  | otherwise = do
      now <- maybe 0 stamp . Map.lookup (prefix code) <$> readIORef (homes c)
      new <- if now /= 0 then pure now else ask c 11 (string (path code)) eight (throwIO . ErrorCall)
      let code' = code {stamp = new}
      code' <$ modifyIORef' (homes c) (Map.insert (prefix code) code')

-- | A library in memory.
data Library = Library
  { order :: !Int
    -- ^ How many were opened before it.
  , image :: !(Ptr ())
    -- ^ For `dlsym`.
  }

foreign import ccall unsafe "addDLL" c_addDLL :: CString -> IO CString
foreign import ccall safe "dlsym" c_dlsym :: Ptr () -> CString -> IO (Ptr ())
foreign import ccall unsafe "insertSymbol" c_insertSymbol :: CString -> CString -> Ptr () -> IO Int

-- | Bring a library into memory if it isn't there.
openLibrary :: Shared -> FilePath -> IO ()
openLibrary s p = missing $ withMVar (opener s) $ \_ -> missing $ do
  -- The linker would open it too, but while it does, no garbage collection can start, and all wait.
  h <- undl <$> dlopen p [RTLD_LAZY, RTLD_LOCAL]
  e <- withCString p c_addDLL
  unless (e == nullPtr) (peekCString e >>= throwIO . userError)
  atomicModifyIORef' (libraries s) (\m -> (Map.insert p (Library (Map.size m) h) m, ()))
  where missing act = readIORef (libraries s) >>= \m -> unless (Map.member p m) act

-- | Note which libraries splices need, for the next server of the project. Those that are no longer
-- among the project's packages are left out, and those that a build can still change: the server would keep them as they were.
remember :: Shared -> FilePath -> IO ()
remember s file = do
  open <- readIORef (libraries s)
  mine <- Set.fromList . map path . filter ((== 0) . stamp) . concatMap Map.elems <$> readIORef (lists s)
  let new = BC.pack (unlines [p | (_, p) <- sort [(order l, p) | (p, l) <- Map.toList open], Set.member p mine])
  old <- atomicModifyIORef' (noted s) (\o -> (new, o))
  unless (new == old) (B.writeFile (file ++ ".new") new >> renameFile (file ++ ".new") file)

-- | Tell GHC's linker where a symbol is, if an open library has it. By itself the linker would look for
-- it in one library after another, and in all that they depend on.
tell :: Shared -> Table -> B.ByteString -> IO ()
tell s table name' = do
  known' <- Set.member name' <$> readIORef (told s)
  open <- readIORef (libraries s)
  forM_ (take 1 [image l | not known', code <- Map.elems (owners table [name']), isLibrary code, Just l <- [Map.lookup (path code) open]]) $ \h -> do
    -- The linker keeps the name.
    let n = B.length name'
    p <- mallocBytes (n + 2)
    let bare = p `plusPtr` 1
    pokeByteOff p 0 (95 :: Word8)
    BU.unsafeUseAsCString name' $ \q -> copyBytes bare q n
    pokeByteOff bare n (0 :: Word8)
    a <- c_dlsym h bare
    if a == nullPtr then free p else do
      _ <- c_insertSymbol p (if underscored then p else bare) a
      key <- BU.unsafePackCStringLen (bare, n)
      modifyIORef' (told s) (Set.insert key)
  where
#if defined(darwin_HOST_OS)
    underscored = True
#else
    underscored = False
#endif

-- | The code that symbols belong to, by path. A symbol of code that isn't in the table is in one of
-- GHC's own libraries, which the server is linked with.
owners :: Table -> [B.ByteString] -> Map.Map FilePath Code
owners t symbols = Map.fromList [(path code, code) | name' <- symbols, code <- owner name']
  where
    -- Both the names of modules and those in them can hold an underscore, so try them all.
    owner name' = [code | i <- B.elemIndices 95 name', Just code <- [Map.lookup (BU.unsafeTake (i + 1) name') t]]

-- | The symbols that an object file refers to and doesn't define, on macOS without their leading underscore.
undefinedSymbols :: FilePath -> IO [B.ByteString]
undefinedSymbols file = do
  b <- B.readFile file
  let number bytes i = foldr (\k n -> n `unsafeShiftL` 8 .|. fromIntegral (B.index b (i + k))) 0 [0 .. bytes - 1] :: Int
      at = number 4
      nameAt = B.takeWhile (/= 0) . (`B.drop` b)
      -- Mach-O, macOS's format
      commands i n
        | n == 0 = []
        | at i == 2 = [(at (i + 8), at (i + 12), at (i + 16))]
        | otherwise = commands (i + at (i + 4)) (n - 1 :: Int)
      inMachO =
        [ nameAt (strings + at entry + 1)
        | (symbols, count, strings) <- commands 32 (at 16)
        , i <- [0 .. count - 1]
        , let entry = symbols + 16 * i
        -- An external symbol that no section holds.
        , BU.unsafeIndex b (entry + 4) .&. 0x0F == 1
        ]
      -- ELF, the format of Linux and others
      sections = number 8 40
      header k = sections + 64 * k
      placeOf k = number 8 (header k + 24)
      -- With many sections the first one has their number.
      howMany = if number 2 60 /= 0 then number 2 60 else number 8 (sections + 32)
      inElf =
        [ nameAt (placeOf (at (header k + 40)) + at entry)
        | k <- [0 .. howMany - 1]
        , at (header k + 4) == 2
        -- Those that no other file sees come first.
        , i <- [at (header k + 44) .. number 8 (header k + 32) `div` 24 - 1]
        , let entry = placeOf k + 24 * i
        , number 2 (entry + 6) == 0
        ]
  if B.length b < 64 then notOne else case at 0 of
    0xFEEDFACF -> pure inMachO
    0x464C457F -> pure inElf
    _ -> notOne
  where notOne = throwIO (ErrorCall (file ++ " is not an object file"))

-- | The value a symbol stands for.
symbolValue :: Conn -> Table -> String -> IO a
symbolValue c table name' = do
  open <- readIORef (libraries (common c))
  let library = [image l | p <- Map.keys (owners table [BC.pack name']), Just l <- [Map.lookup p open]]
  found' <- case library of
    h : _ -> (\a -> if a == nullPtr then Nothing else Just a) <$> withCString name' (c_dlsym h)
    _ -> lookupSymbol name'
  case found' of
    Nothing -> throwIO (ErrorCall ("there is no symbol " ++ name'))
    Just (Ptr a) -> case addrToAny# a of (# x #) -> pure x

-- ---------------------------------------------------------------------------------------------
-- A module's connection

data Conn = Conn
  { common :: Shared
  , exact :: Bool
    -- ^ Whether the exact compiler is at the other end.
  , apart :: Bool
    -- ^ Whether it wants to have what splices print to standard error as a text of its own.
  , sock :: Line
  , unit :: String
  , modul :: String
  , source :: String
  , folder :: FilePath
    -- ^ The package's directory.
  , variables :: [(String, String)]
    -- ^ The environment for the splices. That of two modules can differ, by directories of build tools in `PATH`.
  , own :: Bool
    -- ^ Whether its thread has the package's directory for itself. Then its splices need the process's only if they do input or output, because they can do that in other threads.
  , settled :: IORef Bool
    -- ^ Whether the running splice relies on the process's directory.
  , extensions :: [Extension]
  , homes :: IORef Table
    -- ^ The object files of the project's modules. Those that aren't there yet have the stamp 0.
  , listed :: Word64
    -- ^ Which list of libraries the module may use.
  , uniques :: IORef Word64
  , moreFiles :: IORef Bool
    -- ^ Whether fhc opened another interface file for its last answer.
  , tc :: Env TcGblEnv TcLclEnv
    -- ^ GHC's own environment, for code that sneaks into its type checker, as PyF does to report
    -- errors with a location. Only made if something looks at it.
  , tcMade :: IORef Bool
  , here :: IORef Spot
    -- ^ Where the running splice stands.
  , hereIn :: IORef String
    -- ^ The file it stands in, which is another one than `source` after a line marker.
  , current :: IORef Int
    -- ^ Which splice of the batch it is.
  , answers :: IORef (Map.Map B.ByteString Told)
    -- ^ What fhc has answered in this batch, by question.
  , modules :: IORef (Map.Map (B.ByteString, B.ByteString) (String, String))
    -- ^ The packages and modules of names in answers, so that each is in memory once.
  , notes :: IORef [Note]
    -- ^ Latest first.
  , tops :: IORef [[Dec]]
  , files :: IORef [FilePath]
  , ran :: IORef (Set.Set B.ByteString)
    -- ^ The object files of home modules that splices needed, by prefix. Their paths are others in another worktree, where the answer has to be the same.
  , saved :: IORef (Map.Map TypeRep Dynamic)
  , finals :: IORef [(Spot, Q ())]
  , kept :: IORef (Map.Map Int [Q ()])
    -- ^ Finalizers of the exact compiler's splices, by a number for each splice that had some, the last ones first.
  , lacking :: IORef [String]
    -- ^ What a splice asked for that fhc doesn't do.
  , didIO :: IORef Bool
    -- ^ Whether a splice did input or output, which fhc can't follow.
  , lastMade :: IORef (Int -> String)
    -- ^ The code that the exact compiler's last splice made, as Haskell: of a list of declarations the one with that number. An error message shows it if the code can't be used.
  , temps :: IORef [FilePath]
    -- ^ The names that `addTempFile` has given to files, the last one first. GHC counts them, and fhc deletes the files when it is done with the module. Those that it hasn't
    -- been told about are deleted here.
  , foreigns :: IORef [(Word8, FilePath)]
    -- ^ Code in other languages for the exact compiler (`addForeignFilePath`), the last one first
  }

-- | What is known about a question that was asked before.
data Told
  = Same Any
    -- ^ The answer, for which no number was taken.
  | Once Word64
    -- ^ How many numbers the first answer took. Some of them can be for things that fhc read then, and it won't read them again.
  | Again Word64 Word64 B.ByteString
    -- ^ The answer, for which that many names were made from that number on, as for the one before: the next one is the same but for those numbers.

-- | Start line and column, end line and column.
data Spot = Spot !Int !Int !Int !Int

-- | A message of a splice, or about it.
data Note = Note { saying :: Word8, at :: Maybe (String, Spot), text :: String }

-- | What a note is, as @fhc.th.Note@ has it: a warning or an error that the splice reports, the exception that ended it, why fhc has no answer to a question,
-- and a warning or an error of GHC's own type checker.
warned, reported, threw, unanswered, checkerWarned, checkerReported :: Word8
warned = 0
reported = 1
threw = 2
unanswered = 3
checkerWarned = 4
checkerReported = 5

isError :: Note -> Bool
isError n = saying n `notElem` [warned, checkerWarned]

opening :: Shared -> Line -> Get Conn
opening = openingWith False ((\exts -> [e | x <- exts, Just e <- [Map.lookup (if x == "CPP" then "Cpp" else x) byName]]) <$> listOf str)
  where byName = Map.fromList [(show e, e) | e <- [minBound .. maxBound :: Extension]]

-- | The same for the exact compiler. It gives extensions by their place in GHC's list, in the order in which GHC has them.
openingExactly :: Shared -> Line -> Get Conn
openingExactly = openingWith True (listOf (toEnum <$> word))

openingWith :: Bool -> Get [Extension] -> Shared -> Line -> Get Conn
openingWith whole getExtensions s line = do
  dir <- str
  vars <- listOf ((,) <$> str <*> str)
  u <- str
  m <- str
  file <- str
  on <- getExtensions
  streams <- if whole then (/= 0) <$> word8 else pure False
  base <- word
  which <- word64
  objs <- listOf ((\p f n -> (p, Code p f n (B.null p))) <$> chunk <*> str <*> word64)
  liftIO $ do
    made <- newIORef False
    env <- unsafeInterleaveIO (writeIORef made True >> checkerEnv s u m file)
    mine <- ownDirectory dir
    free' <- newIORef False
    Conn s whole streams line u m file dir vars mine free' on
      <$> newIORef (Map.fromList objs) <*> pure which
      <*> newIORef (fromIntegral base) <*> newIORef False <*> pure env <*> pure made <*> newIORef (Spot 1 1 1 1) <*> newIORef file <*> newIORef 0 <*> newIORef Map.empty <*> newIORef Map.empty
      <*> newIORef [] <*> newIORef [] <*> newIORef [] <*> newIORef Set.empty <*> newIORef Map.empty <*> newIORef []
      <*> newIORef Map.empty <*> newIORef [] <*> newIORef False <*> newIORef (const "") <*> newIORef [] <*> newIORef []

-- | All code the module may use. The modules of a component name the same list of libraries, which
-- is sent once.
tableOf :: Conn -> IO Table
tableOf c = do
  known' <- readIORef (lists (common c))
  mine <- readIORef (homes c)
  Map.union mine <$> case Map.lookup (listed c) known' of
    Just t -> pure t
    Nothing -> do
      t <- ask c 9 (const (pure ())) (Map.fromList <$> listOf ((\p f n -> (p, Code p f (fromIntegral n) True)) <$> chunk <*> str <*> word8)) (throwIO . ErrorCall)
      t <$ atomicModifyIORef' (lists (common c)) (\m -> (Map.insert (listed c) t m, ()))

-- | The environment GHC's type checker starts a module with.
checkerEnv :: Shared -> String -> String -> String -> IO (Env TcGblEnv TcLclEnv)
checkerEnv s u m file = do
  ref <- newIORef (error "no environment")
  let loc = mkRealSrcLoc (fsLit file) 1 1
  _ <- initTc (compiler s) HsSrcFile False (mkModule (stringToUnit u) (mkModuleName m)) (realSrcLocSpan loc) $
    getEnv >>= liftIO . writeIORef ref
  readIORef ref

-- | A group's splices, and the object file that holds their code.
data Batch = Batch { object :: FilePath, splices :: [Splice] }

data Splice = Splice { kind :: Word8, stands :: Spot, body :: Source }

-- | A closure, or a quasi-quoter and its text. Both are given by symbol.
data Source = Closure String | Quoted String String

getBatch :: Get Batch
getBatch = Batch <$> str <*> listOf one
  where
    one = do
      k <- word8
      p <- Spot <$> word <*> word <*> word <*> word
      quasi <- bool
      Splice k p <$> if quasi then Quoted <$> str <*> str else Closure <$> str

runBatch :: Conn -> Batch -> Out -> IO ()
runBatch c b o = do
  table <- tableOf c
  _ <- loadCode c table (object b) [BC.pack q | Splice _ _ (Quoted q _) <- splices b] (pure ())
  broken <- readIORef (lacking c)
  let runnable = if null broken then splices b else []
  number (length runnable) o
  writeIORef (answers c) Map.empty
  running c $ forM_ (zip [0 ..] runnable) $ \(n, s) -> do
    writeIORef (here c) (stands s)
    writeIORef (current c) n
    let q :: IO (Q a)
        q = case body s of
          Closure name' -> symbolValue c table name'
          Quoted quoter t -> do
            quoter' <- symbolValue c table quoter
            pure $ case kind s of
              0 -> unsafeCoerce (quoteExp quoter' t)
              1 -> unsafeCoerce (quotePat quoter' t)
              2 -> unsafeCoerce (quoteType quoter' t)
              _ -> unsafeCoerce (quoteDec quoter' t)
    attempt c o $ case kind s of
      0 -> q >>= runIn c >>= \e -> exp_ e o
      1 -> q >>= runIn c >>= \p -> pat p o
      2 -> q >>= runIn c >>= \t -> type_ t o
      _ -> q >>= runIn c >>= \ds -> decs ds o
  trailer (decs . concat) c o

-- | A splice of the exact compiler.
data One = One
  { firstNew :: Word64
    -- ^ The number for the first new name.
  , sort' :: Word8
    -- ^ As `kind`, and 4 for the value of an annotation.
  , inFile :: String
  , spot :: Spot
  , symbol :: String
  , code :: B.ByteString
    -- ^ An object file. All that it exports starts with the name of a module of its own.
  }

getOne :: Get One
getOne = One <$> eight <*> word8 <*> str <*> (Spot <$> word <*> word <*> word <*> word) <*> str <*> chunk

-- | Write the result of a splice as `attempt` does, and what goes with it.
runOne :: Conn -> One -> Out -> IO ()
runOne c x o = do
  writeIORef (uniques c) (firstNew x)
  writeIORef (here c) (spot x)
  writeIORef (hereIn c) (inFile x)
  writeIORef (answers c) Map.empty
  writeIORef (lastMade c) (const "")
  table <- tableOf c
  me <- getProcessID
  n <- atomicModifyIORef' (written (common c)) (\n -> (n + 1, n))
  let file = filesIn (common c) ++ "/splice-" ++ show me ++ "-" ++ show n ++ ".o"
      -- Purged, its code stays, but its symbols make room for those of the next splice.
      value :: IO (Maybe a)
      value = (B.writeFile file (code x) >> loadCode c table file [] (symbolValue c table (symbol x) <* purgeObj file)) `finally` ignoringIO (removeFile file)
      run :: (a -> Int -> String) -> (a -> Put) -> Q a -> IO ()
      run shown put q = running c (attempt c o (runIn c q >>= \r -> writeIORef (lastMade c) (shown r) >> put r o))
      failed = word8Out 1 o
  case sort' x of
    0 -> value >>= maybe failed (run (const . pprint) exp_)
    1 -> value >>= maybe failed (run (const . pprint) pat)
    2 -> value >>= maybe failed (run (const . pprint) type_)
    4 -> value >>= maybe failed (\a -> running c (attempt c o (annotation a o)))
    _ -> value >>= maybe failed (run (\ds n -> pprint (ds !! n)) decs)
  ending c o

-- | The value of an annotation as an interface file has it (@AnnPayload@).
annotation :: AnnotationWrapper -> Put
annotation (AnnotationWrapper a) o = do
  bh <- openBinMem 4096
  Binary.put_ bh (toSerialized serializeWithData a)
  withBinBuffer bh (\b -> bytesOf b o)

-- | What follows the result of an exact compiler's splice: the names from `addTempFile`, the same as from `trailer`, how many finalizers it leaves, and which files it has added. The finalizers stay here until the
-- compiler asks for them.
ending :: Conn -> Out -> IO ()
ending c o = do
  -- They come first, so that the compiler knows them even if it reads no further. `client` forgets them once they are sent.
  readIORef (temps c) >>= \names -> listOut string (reverse names) o
  -- GHC looks at the declarations of each call when it is made.
  trailer (listOut decs . reverse) c o
  fs <- atomicModifyIORef' (finals c) (\qs -> ([], qs))
  unless (null fs) (modifyIORef' (kept c) (\m -> Map.insert (Map.size m) (map snd fs) m))
  number (length fs) o
  atomicModifyIORef' (foreigns c) (\added -> ([], reverse added)) >>= \added -> listOut (\(language, f) -> word8Out language <> string f) added o

-- | The finalizers of an earlier splice: the number for the first new name, the place that they see as theirs, and which splice it was.
data Left' = Left' Word64 String Spot Int

getLeft :: Get Left'
getLeft = Left' <$> eight <*> str <*> (Spot <$> word <*> word <*> word <*> word) <*> word

runLeft :: Conn -> Left' -> Out -> IO ()
runLeft c (Left' first file at' which) o = do
  writeIORef (uniques c) first
  writeIORef (here c) at'
  writeIORef (hereIn c) file
  writeIORef (answers c) Map.empty
  qs <- Map.findWithDefault [] which <$> readIORef (kept c)
  running c (attempt c o (mapM_ (runIn c) qs))
  ending c o

-- | Run what splices left for the end of the module.
finishing :: Conn -> Out -> IO ()
finishing c o = do
  number 0 o
  -- Finalizers return nothing, so what `attempt` writes is of no use.
  scratch <- output (exact c)
  -- More than there are splices: none of them asks.
  writeIORef (current c) maxBound
  writeIORef (answers c) Map.empty
  let loop = do
        qs <- atomicModifyIORef' (finals c) (\qs -> ([], reverse qs))
        forM_ qs $ \(p, q) -> writeIORef (here c) p >> attempt c scratch (runIn c q)
        unless (null qs) loop
  running c loop
  release scratch
  trailer (decs . concat) c o

-- | The connection that each thread runs splices for.
conns :: IORef (Map.Map ThreadId Conn)
conns = unsafePerformIO (newIORef Map.empty)
{-# NOINLINE conns #-}

-- | Run splices for `c` in this thread.
running :: Conn -> IO a -> IO a
running c act = do
  me <- myThreadId
  bracket_ (enter (environment s) setEnvironment (variables c)) (leave (environment s)) $
    bracket_
      (atomicModifyIORef' conns (\m -> (Map.insert me c m, ())))
      (atomicModifyIORef' conns (\m -> (Map.delete me m, ())) >> unsettle)
      (unless (own c) (settle c) >> act)
  where
    s = common c
    unsettle = atomicModifyIORef' (settled c) (\b -> (False, b)) >>= \held -> when held (leave (whereabouts s))

-- | Let the running splice rely on the process's directory. Who holds that one waits for nobody here, so nobody waits for ever.
settle :: Conn -> IO ()
settle c = do
  held <- readIORef (settled c)
  unless held (mask_ (enter (whereabouts (common c)) setCurrentDirectory (folder c) >> writeIORef (settled c) True))

-- | Write a splice's result: 0 and the syntax, or 1 when it failed. The syntax is lazy, so the
-- splice's code may still fail while it is written. The exact compiler also gets the place where the
-- syntax ends: it reads what follows even if it can't use the syntax.
attempt :: Conn -> Out -> IO () -> IO ()
attempt c o act = do
  back <- snapshot o
  r <- try (word8Out 0 o >> if exact c then ended act o else act)
  collect c
  case r of
    Right () -> pure ()
    Left e -> do
      restore back o
      word8Out 1 o
      case fromException e of
        Just IOEnvFailure -> pure ()
        _ | Just (_ :: SomeAsyncException) <- fromException e, fromException e /= Just HeapOverflow -> throwIO e
          | otherwise -> do
              shown <- if exact c then showing e else do
                shown <- safely (displayException e)
                pure ("Exception when trying to run compile-time code:\n  " ++ intercalate "\n  " (lines shown))
              noteHere c threw shown

-- | Write something with the place where it ends in front of it, as eight bytes.
ended :: IO () -> Out -> IO ()
ended act o = do
  at' <- peek (used o)
  fixed 0 o
  act
  end <- peek (used o)
  p <- peek (start o)
  -- The receiver takes off the four bytes of the message's length.
  pokeByteOff p at' (fromIntegral (end - 4) :: Word64)

-- | An exception as GHC shows it. If showing it throws another one, GHC shows that instead (@safeShowException@).
showing :: SomeException -> IO String
showing e = (let s = show e in foldr seq () s `seq` pure s) `catch` showing

-- | Showing an exception can throw another.
safely :: String -> IO String
safely s = (length s `seq` pure s) `catch` \e -> do
  inner <- safely (displayException (e :: SomeException))
  pure ("exception when showing an exception: " ++ inner)

-- | Everything that goes with a batch's results. `added` writes the declarations of `addTopDecls`, those of the last call first, as GHC has them.
trailer :: ([[Dec]] -> Put) -> Conn -> Out -> IO ()
trailer added c o = do
  ns <- takeAll (notes c)
  listOut (\n -> word8Out (saying n) <> maybeOut (\(f, p) -> string f <> spotOut p) (at n) <> string (text n)) ns o
  atomicModifyIORef' (tops c) (\xs -> ([], xs)) >>= \ds -> added ds o
  fs <- takeAll (files c)
  listOut string fs o
  ls <- takeAll (lacking c)
  listOut string ls o
  os <- atomicModifyIORef' (ran c) (\r -> (Set.empty, Set.toList r))
  listOut bytesOf os o
  atomicModifyIORef' (didIO c) (\b -> (False, b)) >>= \b -> boolOut b o
  where
    takeAll r = reverse <$> atomicModifyIORef' r (\xs -> ([], xs))
    spotOut (Spot a b x y) = number a <> number b <> number x <> number y

note :: Conn -> Note -> IO ()
note c n = modifyIORef' (notes c) (n :)

-- | A message about the running splice.
noteHere :: Conn -> Word8 -> String -> IO ()
noteHere c what msg = do
  p <- readIORef (here c)
  file <- readIORef (hereIn c)
  note c (Note what (Just (file, p)) msg)

-- | Take over the messages that went to GHC's own type checker.
collect :: Conn -> IO ()
collect c = do
  made <- readIORef (tcMade c)
  when made $ do
    let ref = tcl_errs (env_lcl (tc c))
    messages <- atomicModifyIORef' ref (\m -> (emptyMessages, m))
    forM_ (bagToList (getMessages messages)) $ \m -> do
      let shown = renderWithContext defaultSDocContext (formatBulleted (diagnosticMessage' (errMsgDiagnostic m)))
          spot = case errMsgSpan m of
            RealSrcSpan r _ -> Just (unpackFS (srcSpanFile r), Spot (srcSpanStartLine r) (srcSpanStartCol r) (srcSpanEndLine r) (srcSpanEndCol r))
            _ -> Nothing
      note c (Note (if errMsgSeverity m == SevError then checkerReported else checkerWarned) spot shown)
  where
#if __GLASGOW_HASKELL__ >= 906
    diagnosticMessage' d = diagnosticMessage (defaultDiagnosticOpts' d) d
    defaultDiagnosticOpts' :: forall a. Diagnostic a => a -> DiagnosticOpts a
    defaultDiagnosticOpts' _ = defaultDiagnosticOpts @a
#endif

-- ---------------------------------------------------------------------------------------------
-- The monad splices run in

-- | The same as GHC's `TcM` in memory, so that code written for that one runs here too.
newtype S a = S (Env TcGblEnv TcLclEnv -> IO a)

unS :: S a -> Env TcGblEnv TcLclEnv -> IO a
unS (S f) = f

instance Functor S where
  fmap f (S g) = S (fmap f . g)

instance Applicative S where
  pure x = S (\_ -> pure x)
  (<*>) = ap

instance Monad S where
  S m >>= f = S (\e -> m e >>= \x -> unS (f x) e)

instance MonadFail S where
  fail _ = liftIO (throwIO IOEnvFailure)

instance MonadIO S where
  liftIO m = S (\_ -> m)

runIn :: Conn -> Q a -> IO a
runIn c q = unS (runQ q) (tc c)

-- | With the connection of this thread.
conn :: (Conn -> IO a) -> S a
conn f = liftIO $ do
  me <- myThreadId
  m <- readIORef conns
  maybe (throwIO (ErrorCall "Template Haskell code ran outside a splice")) f (Map.lookup me m)

instance Quasi S where
  qNewName s = conn $ \c -> do
    n <- atomicModifyIORef' (uniques c) (\n -> (n + 1, n))
    pure (mkNameU s (fromIntegral n))
  -- A text that can't be computed is the splice's fault, so that has to come out here (@seqList@).
  qReport bad msg = conn $ \c -> foldr seq () msg `seq` noteHere c (if bad then reported else warned) msg
  qRecover (S handler) (S main') = S $ \env -> do
    c <- unS (conn pure) env
    collect c
    before <- readIORef (notes c)
    writeIORef (notes c) []
    r <- try (main' env) `onException` (collect c >> modifyIORef' (notes c) (++ before))
    collect c
    new <- readIORef (notes c)
    case r of
      Right x | not (any isError new) -> x <$ writeIORef (notes c) (new ++ before)
      Right _ -> writeIORef (notes c) before >> handler env
      Left IOEnvFailure -> writeIORef (notes c) before >> handler env
  qLookupName types s = asking 1 (boolOut types <> string s) (maybeOf nameIn)
  qReify n = asking 2 (name n) info
  qReifyFixity n = asking 3 (name n) (maybeOf fixity)
  qReifyType n = asking 4 (name n) typeIn
  qReifyInstances n ts = conn (pure . exact) >>= \e -> asking 5 (if e then instancesOf n ts else name n <> listOut type_ ts) (listOf dec)
  qReifyRoles n = asking 6 (name n) (listOf role)
  qReifyModule (Module (PkgName p) (ModName m)) = asking 7 (string p <> string m) $
    ModuleInfo <$> listOf ((\p' m' -> Module (PkgName p') (ModName m')) <$> str <*> str)
  qReifyConStrictness n = asking 8 (name n) (listOf decided)
    where decided = ([DecidedLazy, DecidedStrict, DecidedUnpack] !!) . fromIntegral <$> word8
  -- fhc sends them all. Those of another type don't count.
  qReifyAnnotations target = conn (pure . exact) >>= \e -> if not e then lacks "reifyAnnotations" else do
    all' <- askingAnew 13 about (listOf chunk)
    mapMaybe (fromSerialized deserializeWithData) <$> liftIO (mapM (\b -> unsafeUnpackBinBuffer b >>= Binary.get) all')
    where about = case target of
            AnnLookupName n -> boolOut True <> name n
            AnnLookupModule (Module (PkgName p) (ModName m)) -> boolOut False <> string p <> string m
  qLocation = conn $ \c -> do
    Spot l1 c1 l2 c2 <- readIORef (here c)
    file <- readIORef (hereIn c)
    pure (Loc file (unit c) (modul c) (l1, c1) (l2, c2))
  qGetPackageRoot = pure "."
  qRunIO act = liftIO $ do
    me <- myThreadId
    readIORef conns >>= maybe (pure ()) (\c -> writeIORef (didIO c) True >> settle c) . Map.lookup me
    act
  qAddDependentFile f = conn $ \c -> modifyIORef' (files c) (f :)
  qAddTempFile suffix = conn $ \c -> do
    -- As with GHC, there is no such file yet. Nobody else can write in this folder.
    me <- getProcessID
    let unused = do
          n <- atomicModifyIORef' (written (common c)) (\n -> (n + 1, n))
          let f = filesIn (common c) </> ("ghc" ++ show me ++ "_" ++ show n) <.> suffix
          there <- doesFileExist f
          if there then unused else pure f
    f <- unused
    f <$ modifyIORef' (temps c) (f :)
  qAddTopDecls ds = conn $ \c -> modifyIORef' (tops c) (ds :)
  qAddForeignFilePath language f = conn (pure . exact) >>= \e -> if e then conn (\c -> modifyIORef' (foreigns c) ((languageNumber language, f) :)) else lacks "addForeignSource"
  qAddModFinalizer q = conn $ \c -> readIORef (here c) >>= \p -> modifyIORef' (finals c) ((p, q) :)
  qAddCorePlugin _ = lacks "addCorePlugin"
  qGetQ :: forall a. Typeable a => S (Maybe a)
  qGetQ = conn $ \c -> (Map.lookup (typeRep (Proxy :: Proxy a)) >=> fromDynamic) <$> readIORef (saved c)
  qPutQ x = conn $ \c -> modifyIORef' (saved c) (Map.insert (typeOf x) (toDyn x))
  qIsExtEnabled e = conn (pure . elem e . extensions)
  qExtsEnabled = conn (pure . extensions)
  -- The other compiler writes no documentation. GHC refuses it for things of other modules.
  qPutDoc place text = conn (pure . exact) >>= \e -> when e $ askingAnew 10 (string text <> docPlace place) (pure ())
  qGetDoc place = conn (pure . exact) >>= \e -> if e then askingAnew 12 (docPlace place) (maybeOf str) else lacks "getDoc"

-- | A language as @fhc.exact.core.ForeignFile@ has it
languageNumber :: ForeignSrcLang -> Word8
languageNumber l = case l of
  LangC -> 0
  LangCxx -> 1
  LangObjc -> 2
  LangObjcxx -> 3
  RawObject -> 4
  _ -> 5

-- | What a comment is about, for the exact compiler: also as the text that its messages show.
docPlace :: DocLoc -> Put
docPlace place = case place of
  ModuleDoc -> word8Out 0 <> string ""
  DeclDoc n -> word8Out 1 <> string (pprint n) <> name n
  ArgDoc n i -> word8Out 2 <> string (pprint n) <> number i <> name n
  InstDoc t -> case classOf t of
    Nothing -> word8Out 3 <> string (pprint t)
    Just n -> word8Out 4 <> string (pprint t) <> instancesOf n (argumentsOf t)

-- | A class or family with types, for the exact compiler: also as the texts that its messages show.
instancesOf :: Name -> [Type] -> Put
instancesOf n ts = name n <> listOut type_ ts <> string (pprint n) <> listOut (string . pprint) ts

-- | The class or family of an instance, as GHC takes the type apart (@lookupThInstName@).
classOf :: Type -> Maybe Name
classOf t = case t of
  AppT f _ -> classOf f
  SigT x _ -> classOf x
  ParensT x -> classOf x
  VarT n -> Just n
  ConT n -> Just n
  PromotedT n -> Just n
  InfixT _ n _ -> Just n
  UInfixT _ n _ -> Just n
  PromotedInfixT _ n _ -> Just n
  PromotedUInfixT _ n _ -> Just n
  _ -> Nothing

-- | Its arguments, as GHC finds them: it looks into the last one.
argumentsOf :: Type -> [Type]
argumentsOf t = case t of
  AppT _ x -> go x
  _ -> []
  where
    go (AppT f x) = f : go x
    go x = [x]

-- | Something only GHC can do. fhc then leaves the module to GHC.
lacks :: String -> S a
lacks what = conn $ \c -> modifyIORef' (lacking c) (what :) >> throwIO IOEnvFailure

-- | Put a question to fhc and wait for the answer. When it has none, say why and call the last
-- argument.
ask :: Conn -> Word8 -> Put -> Get a -> (String -> IO a) -> IO a
ask c what question answer none = do
  o <- asked c what question
  waitFor c o answer none

-- | A question as it is sent.
asked :: Conn -> Word8 -> Put -> IO Out
asked c what question = do
  o <- output (exact c)
  word8Out 2 o
  word8Out what o
  when (exact c) (fixed 0 o)
  o <$ question o

-- | Send a question and read the answer.
waitFor :: Conn -> Out -> Get a -> (String -> IO a) -> IO a
waitFor c o answer none = fst <$> waitForAll c o answer none

-- | The same, with the bytes of the answer.
waitForAll :: Conn -> Out -> Get a -> (String -> IO a) -> IO (a, B.ByteString)
waitForAll c o answer none = do
  when (exact c) $ do
    p <- peek (start o)
    readIORef (uniques c) >>= pokeByteOff p 6
  send (to (sock c)) o
  release o
  reply <- receive (from (sock c))
  case reply of
    Nothing -> throwIO ThreadKilled
    Just b -> do
      i <- input (modules c) id b
      when (exact c) (runGet eight i >>= writeIORef (uniques c) >> runGet eight i >>= writeIORef (moreFiles c) . (/= 0))
      status <- runGet word8 i
      -- An error after which GHC goes on with an answer, such as that a name is ambiguous
      when (status == 2) (runGet str i >>= noteHere c unanswered)
      n <- readIORef (offset i)
      x <- if status /= 1 then runGet answer i else runGet str i >>= none
      pure (x, B.drop n b)

-- | Put a question from a splice to fhc. Splices ask the same over and over, such as what a type is that
-- many others mention, so the answers are kept while the batch runs.
asking :: Word8 -> Put -> Get a -> S a
asking what question answer = conn $ \c -> do
  at' <- readIORef (current c)
  o <- asked c what (number at' <> question)
  n <- peek (used o)
  key <- peek (start o) >>= \p -> B.packCStringLen (castPtr p `plusPtr` 4, n - 4)
  known' <- Map.lookup key <$> readIORef (answers c)
  before <- readIORef (uniques c)
  case known' of
    -- The key says which question it is, and that decides the type.
    Just (Same x) -> unsafeCoerce x <$ release o
    Just (Again first count b) -> do
      release o
      writeIORef (uniques c) (before + count)
      input (modules c) (\u -> if u - first < count then u - first + before else u) b >>= runGet answer
    _ -> do
      said <- length <$> readIORef (notes c)
      (x, b) <- answered c o answer
      after <- readIORef (uniques c)
      saidNow <- length <$> readIORef (notes c)
      more <- readIORef (moreFiles c)
      -- With another interface file there can be more instances than in the answers so far.
      when more (writeIORef (answers c) Map.empty)
      let count = after - before
          now | count == 0 = Same (unsafeCoerce x)
              | Just (Once n) <- known', n == count = Again before count b
              | otherwise = Once count
      -- An answer that comes with an error brings it each time.
      x <$ when (said == saidNow && not more) (modifyIORef' (answers c) (Map.insert key now))

-- | The same about something that splices change: the answer can be another one the next time.
askingAnew :: Word8 -> Put -> Get a -> S a
askingAnew what question answer = conn $ \c -> do
  at' <- readIORef (current c)
  o <- asked c what (number at' <> question)
  fst <$> answered c o answer

-- | The answer to a question that is written.
answered :: Conn -> Out -> Get a -> IO (a, B.ByteString)
answered c o answer = waitForAll c o answer $ \why -> do
  -- An empty reason means that fhc can't tell, but GHC might.
  if null why then modifyIORef' (lacking c) ("a question that fhc can't answer" :) else noteHere c unanswered why
  throwIO IOEnvFailure

-- ---------------------------------------------------------------------------------------------
-- Writing

-- | A buffer that grows, and the names already in it.
data Out = Out
  { start :: Ptr (Ptr Word8)
  , room :: Ptr Int
  , used :: Ptr Int
  , known :: IORef Names
  , origins :: IORef (Map.Map (String, String) Int)
  , whole :: Bool
    -- ^ Whether pragmas and the exact value of every fraction count.
  }

type Put = Out -> IO ()

-- | An empty message, with space for its length.
output :: Bool -> IO Out
output all' = do
  s <- malloc
  r <- malloc
  u <- malloc
  p <- mallocBytes 4096
  poke s p >> poke r 4096 >> poke u 4
  Out s r u <$> newIORef (Names 0 IntMap.empty) <*> newIORef Map.empty <*> pure all'

release :: Out -> IO ()
release o = peek (start o) >>= free >> free (start o) >> free (room o) >> free (used o)

snapshot :: Out -> IO (Int, Names, Map.Map (String, String) Int)
snapshot o = (,,) <$> peek (used o) <*> readIORef (known o) <*> readIORef (origins o)

restore :: (Int, Names, Map.Map (String, String) Int) -> Out -> IO ()
restore (n, k, g) o = poke (used o) n >> writeIORef (known o) k >> writeIORef (origins o) g

-- | Make sure that `n` more bytes fit, and return where they go.
space :: Int -> Out -> IO (Ptr Word8)
space n o = do
  u <- peek (used o)
  r <- peek (room o)
  p <- peek (start o)
  if u + n <= r then pure (p `plusPtr` u) else do
    let r' = max (2 * r) (u + n)
    p' <- reallocBytes p r'
    poke (start o) p' >> poke (room o) r'
    pure (p' `plusPtr` u)

word8Out :: Word8 -> Put
word8Out b o = do
  p <- space 1 o
  poke p b
  u <- peek (used o)
  poke (used o) (u + 1)

tag :: Word8 -> Put
tag = word8Out

-- | Eight bytes, lowest first.
fixed :: Word64 -> Put
fixed n o = do
  p <- space 8 o
  poke (castPtr p) n
  u <- peek (used o)
  poke (used o) (u + 8)

boolOut :: Bool -> Put
boolOut b = word8Out (if b then 1 else 0)

-- | Seven bits a byte, lowest first; the top bit says that more follow.
wide :: Word64 -> Put
wide n o
  | n < 128 = word8Out (fromIntegral n) o
  | otherwise = word8Out (fromIntegral (n .&. 127) .|. 128) o >> wide (n `shiftR` 7) o

number :: Int -> Put
number = wide . fromIntegral

bytesOf :: B.ByteString -> Put
bytesOf b o = do
  let n = B.length b
  number n o
  p <- space n o
  BU.unsafeUseAsCString b (\q -> copyBytes p (castPtr q) n)
  u <- peek (used o)
  poke (used o) (u + n)

-- | UTF-8, where a lone surrogate is written like any other character.
string :: String -> Put
string s o = do
  let size = sum' (map width s)
  number size o
  p <- space size o
  let go _ [] = pure ()
      go i (c : cs)
        | n < 0x80 = put 0 n >> go (i + 1) cs
        | n < 0x800 = put 0 (0xC0 .|. shiftR n 6) >> put 1 (low n) >> go (i + 2) cs
        | n < 0x10000 = put 0 (0xE0 .|. shiftR n 12) >> put 1 (low (shiftR n 6)) >> put 2 (low n) >> go (i + 3) cs
        | otherwise = put 0 (0xF0 .|. shiftR n 18) >> put 1 (low (shiftR n 12)) >> put 2 (low (shiftR n 6)) >> put 3 (low n) >> go (i + 4) cs
        where
          n = ord c
          low x = 0x80 .|. (x .&. 0x3F)
          put k x = pokeByteOff p (i + k) (fromIntegral x :: Word8)
  go (0 :: Int) s
  u <- peek (used o)
  poke (used o) (u + size)
  where
    width c
      | c < '\x80' = 1
      | c < '\x800' = 2
      | c < '\x10000' = 3
      | otherwise = 4 :: Int
    sum' = go 0 where
      go !n [] = n
      go !n (x : xs) = go (n + x) xs

listOut :: (a -> Put) -> [a] -> Put
listOut f xs o = number (length xs) o >> mapM_ (\x -> f x o) xs

maybeOut :: (a -> Put) -> Maybe a -> Put
maybeOut _ Nothing = word8Out 0
maybeOut f (Just x) = word8Out 1 <> f x

-- | How many names were written, and the place of each, by `hashed`. A result has hundreds of thousands of names, but few different ones.
data Names = Names !Int !(IntMap.IntMap Places)

data Places = Place' !Name !Int Places | NoPlace

-- | The text of a name and its number, but not its module: that is long, and names of the same text in several modules are rare.
hashed :: Name -> Int
hashed (Name (OccName occ) flavour) = go 5381 occ
  where
    go !h (c : cs) = go (h * 33 + ord c) cs
    go !h [] = case flavour of
      NameS -> h
      NameQ _ -> h + 1
      NameU u -> h * 33 + fromIntegral u
      NameL u -> h * 33 + fromIntegral u + 1
      NameG {} -> h + 2

placeOf :: Name -> Places -> Int
placeOf _ NoPlace = 0
placeOf n (Place' m i more) = if sameName n m then i else placeOf n more

-- | As `==`, but quick if the parts are the same in memory.
sameName :: Name -> Name -> Bool
sameName (Name (OccName a) x) (Name (OccName b) y) = same a b && case (x, y) of
  (NameG VarName (PkgName p) (ModName m), NameG VarName (PkgName q) (ModName n)) -> same m n && same p q
  (NameG DataName (PkgName p) (ModName m), NameG DataName (PkgName q) (ModName n)) -> same m n && same p q
  (NameG TcClsName (PkgName p) (ModName m), NameG TcClsName (PkgName q) (ModName n)) -> same m n && same p q
  _ -> x == y

same :: String -> String -> Bool
same !a !b = isTrue# (reallyUnsafePtrEquality# a b) || a == b

-- | A name in full the first time, then its place among the names written.
name :: Name -> Put
name n@(Name (OccName occ) flavour) o = do
  Names count m <- readIORef (known o)
  let h = hashed n
      there = IntMap.findWithDefault NoPlace h m
  case placeOf n there of
    i | i > 0 -> number i o
    _ -> do
      number 0 o
      string occ o
      case flavour of
        NameS -> tag 0 o
        NameQ (ModName q) -> (tag 1 <> string q) o
        NameU u -> (tag 2 <> wide (fromIntegral u)) o
        NameL u -> (tag 3 <> wide (fromIntegral u)) o
        NameG VarName p q -> (tag 4 <> origin p q) o
        NameG DataName p q -> (tag 5 <> origin p q) o
        NameG TcClsName p q -> (tag 6 <> origin p q) o
#if __GLASGOW_HASKELL__ >= 908
        NameG (FldName parent) p q -> (tag 7 <> origin p q <> string parent) o
#endif
      -- After its parts were forced: they may have thrown.
      writeIORef (known o) $! Names (count + 1) (IntMap.insert h (Place' n (count + 1) there) m)
  where
    origin (PkgName p) (ModName q) out = do
      m <- readIORef (origins out)
      case Map.lookup (p, q) m of
        Just i -> number i out
        Nothing -> do
          (number 0 <> string p <> string q) out
          writeIORef (origins out) (Map.insert (p, q) (Map.size m + 1) m)

-- | The sign and size of a number: 0 and 1 for one that fits 64 bits, 2 and 3 for the digits of
-- a longer one.
integer :: Integer -> Put
integer n
  | n >= 0 = if n < bound then tag 0 <> wide (fromInteger n) else tag 2 <> string (show n)
  | n > negate bound = tag 1 <> wide (fromInteger (negate n))
  | otherwise = tag 3 <> string (show (negate n))
  where bound = 18446744073709551616

-- | A fraction as a decimal literal when it has one, else its two parts.
rational :: Rational -> Put
rational r = \o -> (boolOut (r < 0) <> case decimal (abs r) of
  Just s | not (whole o) -> tag 0 <> string s
  _ -> tag 1 <> integer (numerator (abs r)) <> integer (denominator r)) o
  where
    decimal x =
      let d = denominator x
          strip p k n = if n `mod` p == 0 then strip p (k + 1) (n `div` p) else (k :: Int, n)
          (twos, d') = strip 2 0 d
          (fives, d'') = strip 5 0 d'
          places = max 1 (max twos fives)
          digits = show (numerator x * 10 ^ places `div` d)
          padded = replicate (places + 1 - length digits) '0' ++ digits
          (whole, part) = splitAt (length padded - places) padded
      in if d'' == 1 then Just (whole ++ "." ++ part) else Nothing

exp_ :: Exp -> Put
exp_ e = case e of
  VarE n -> tag 1 <> name n
  ConE n -> tag 2 <> name n
  LitE l -> tag 3 <> lit l
  AppE f x -> tag 4 <> exp_ f <> exp_ x
  AppTypeE f t -> tag 5 <> exp_ f <> type_ t
  InfixE a f b -> tag 6 <> maybeOut exp_ a <> exp_ f <> maybeOut exp_ b
  UInfixE a f b -> tag 7 <> exp_ a <> exp_ f <> exp_ b
  ParensE x -> tag 8 <> exp_ x
  LamE ps x -> tag 9 <> listOut pat ps <> exp_ x
  LamCaseE ms -> tag 10 <> listOut match_ ms
  LamCasesE cs -> tag 11 <> listOut clause_ cs
  TupE xs -> tag 12 <> listOut (maybeOut exp_) xs
  UnboxedTupE xs -> tag 13 <> listOut (maybeOut exp_) xs
  UnboxedSumE x a n -> tag 14 <> exp_ x <> number a <> number n
  CondE a b c -> tag 15 <> exp_ a <> exp_ b <> exp_ c
  MultiIfE as -> tag 16 <> listOut guarded as
  LetE ds x -> tag 17 <> decs ds <> exp_ x
  CaseE x ms -> tag 18 <> exp_ x <> listOut match_ ms
  DoE m ss -> tag 19 <> maybeOut modName m <> listOut stmt ss
  MDoE m ss -> tag 20 <> maybeOut modName m <> listOut stmt ss
  CompE ss -> tag 21 <> listOut stmt ss
  ArithSeqE r -> tag 22 <> case r of
    FromR a -> exp_ a <> none <> none
    FromThenR a b -> exp_ a <> maybeOut exp_ (Just b) <> none
    FromToR a b -> exp_ a <> none <> maybeOut exp_ (Just b)
    FromThenToR a b c -> exp_ a <> maybeOut exp_ (Just b) <> maybeOut exp_ (Just c)
  ListE xs -> tag 23 <> listOut exp_ xs
  SigE x t -> tag 24 <> exp_ x <> type_ t
  RecConE n fs -> tag 25 <> name n <> listOut field fs
  RecUpdE x fs -> tag 26 <> exp_ x <> listOut field fs
  StaticE x -> tag 27 <> exp_ x
  UnboundVarE n -> tag 28 <> name n
  LabelE s -> tag 29 <> string s
  ImplicitParamVarE s -> tag 30 <> string s
  GetFieldE x s -> tag 31 <> exp_ x <> string s
  ProjectionE ss -> tag 32 <> listOut string (toList ss)
#if __GLASGOW_HASKELL__ >= 908
  TypedBracketE x -> tag 33 <> exp_ x
  TypedSpliceE x -> tag 34 <> exp_ x
#endif
#if __GLASGOW_HASKELL__ >= 910
  TypeE t -> tag 35 <> type_ t
#endif
  where
    field (n, x) = name n <> exp_ x
    modName (ModName m) = string m
    none = word8Out 0

lit :: Lit -> Put
lit l = case l of
  CharL c -> tag 1 <> number (ord c)
  StringL s -> tag 2 <> string s
  IntegerL n -> tag 3 <> integer n
  RationalL r -> tag 4 <> rational r
  IntPrimL n -> tag 5 <> integer n
  WordPrimL n -> tag 6 <> integer n
  FloatPrimL r -> tag 7 <> rational r
  DoublePrimL r -> tag 8 <> rational r
  StringPrimL ws -> tag 9 <> bytesOf (B.pack ws)
  BytesPrimL (Bytes p off size) -> \o -> do
    b <- withForeignPtr p $ \q -> B.packCStringLen (castPtr q `plusPtr` fromIntegral off, fromIntegral size)
    (tag 9 <> bytesOf b) o
  CharPrimL c -> tag 11 <> number (ord c)

guarded :: (Guard, Exp) -> Put
guarded (g, x) = (case g of
  NormalG c -> tag 0 <> exp_ c
  PatG ss -> tag 1 <> listOut stmt ss) <> exp_ x

bodyOut :: Body -> Put
bodyOut (NormalB x) = tag 0 <> exp_ x
bodyOut (GuardedB as) = tag 1 <> listOut guarded as

match_ :: Match -> Put
match_ (Match p b ds) = pat p <> bodyOut b <> decs ds

clause_ :: Clause -> Put
clause_ (Clause ps b ds) = listOut pat ps <> bodyOut b <> decs ds

stmt :: Stmt -> Put
stmt s = case s of
  BindS p x -> tag 1 <> pat p <> exp_ x
  LetS ds -> tag 2 <> decs ds
  NoBindS x -> tag 3 <> exp_ x
  ParS sss -> tag 4 <> listOut (listOut stmt) sss
  RecS ss -> tag 5 <> listOut stmt ss

pat :: Pat -> Put
pat p = case p of
  LitP l -> tag 1 <> lit l
  VarP n -> tag 2 <> name n
  TupP ps -> tag 3 <> listOut pat ps
  UnboxedTupP ps -> tag 4 <> listOut pat ps
  UnboxedSumP q a n -> tag 5 <> pat q <> number a <> number n
  ConP n ts ps -> tag 6 <> name n <> listOut type_ ts <> listOut pat ps
  InfixP a n b -> tag 7 <> pat a <> name n <> pat b
  UInfixP a n b -> tag 8 <> pat a <> name n <> pat b
  ParensP q -> tag 9 <> pat q
  TildeP q -> tag 10 <> pat q
  BangP q -> tag 11 <> pat q
  AsP n q -> tag 12 <> name n <> pat q
  WildP -> tag 13
  RecP n fs -> tag 14 <> name n <> listOut (\(f, q) -> name f <> pat q) fs
  ListP ps -> tag 15 <> listOut pat ps
  SigP q t -> tag 16 <> pat q <> type_ t
  ViewP x q -> tag 17 <> exp_ x <> pat q
#if __GLASGOW_HASKELL__ >= 910
  TypeP t -> tag 18 <> type_ t
  InvisP t -> tag 19 <> type_ t
#endif

type_ :: Type -> Put
type_ t = case t of
  ForallT bs c x -> tag 1 <> listOut binderOut bs <> cxt_ c <> type_ x
  ForallVisT bs x -> tag 2 <> listOut binderOut bs <> type_ x
  AppT f x -> tag 3 <> type_ f <> type_ x
  AppKindT f k -> tag 4 <> type_ f <> type_ k
  SigT x k -> tag 5 <> type_ x <> type_ k
  VarT n -> tag 6 <> name n
  ConT n -> tag 7 <> name n
  PromotedT n -> tag 8 <> name n
  InfixT a n b -> tag 9 <> type_ a <> name n <> type_ b
  UInfixT a n b -> tag 10 <> type_ a <> name n <> type_ b
  PromotedInfixT a n b -> tag 11 <> type_ a <> name n <> type_ b
  PromotedUInfixT a n b -> tag 12 <> type_ a <> name n <> type_ b
  ParensT x -> tag 13 <> type_ x
  TupleT n -> tag 14 <> number n
  UnboxedTupleT n -> tag 15 <> number n
  UnboxedSumT n -> tag 16 <> number n
  ArrowT -> tag 17
  MulArrowT -> tag 18
  EqualityT -> tag 19
  ListT -> tag 20
  PromotedTupleT n -> tag 21 <> number n
  PromotedNilT -> tag 22
  PromotedConsT -> tag 23
  StarT -> tag 24
  ConstraintT -> tag 25
  LitT l -> tag 26 <> case l of
    NumTyLit n -> tag 0 <> integer n
    StrTyLit s -> tag 1 <> string s
    CharTyLit c -> tag 2 <> number (ord c)
  WildCardT -> tag 27
  ImplicitParamT s x -> tag 28 <> string s <> type_ x

cxt_ :: Cxt -> Put
cxt_ = listOut type_

-- | How a binder may be given: 0 for the usual way, 1 for `{a}` in a `forall` and `@a` in a
-- declaration.
class Flag f where
  flagOut :: f -> Word8
  flagIn :: Word8 -> f

instance Flag () where
  flagOut _ = 0
  flagIn _ = ()

instance Flag Specificity where
  flagOut s = if s == InferredSpec then 1 else 0
  flagIn n = if n == 1 then InferredSpec else SpecifiedSpec

#if __GLASGOW_HASKELL__ >= 908
instance Flag BndrVis where
  flagOut s = if s == BndrInvis then 1 else 0
  flagIn n = if n == 1 then BndrInvis else BndrReq
#endif

binderOut :: Flag f => TyVarBndr f -> Put
binderOut b = case b of
  PlainTV n f -> word8Out (flagOut f) <> name n <> word8Out 0
  KindedTV n f k -> word8Out (flagOut f) <> name n <> word8Out 1 <> type_ k

-- | Declarations, without the pragmas that fhc's fast compiler ignores if they are for that one.
decs :: [Dec] -> Put
decs ds o = listOut decOut (if whole o then ds else filter used' ds) o
  where
    used' (PragmaD (CompleteP {})) = True
    used' (PragmaD _) = False
    used' _ = True

decOut :: Dec -> Put
decOut d = case d of
  FunD n cs -> tag 1 <> name n <> listOut clause_ cs
  ValD p b ds -> tag 2 <> pat p <> bodyOut b <> decs ds
  DataD c n bs k cons ders -> tag 3 <> cxt_ c <> name n <> listOut binderOut bs <> maybeOut type_ k <> listOut con cons <> listOut deriv ders
  NewtypeD c n bs k co ders -> tag 4 <> cxt_ c <> name n <> listOut binderOut bs <> maybeOut type_ k <> con co <> listOut deriv ders
  TypeDataD n bs k cons -> tag 5 <> name n <> listOut binderOut bs <> maybeOut type_ k <> listOut con cons
  TySynD n bs t -> tag 6 <> name n <> listOut binderOut bs <> type_ t
  ClassD c n bs fds ds -> tag 7 <> cxt_ c <> name n <> listOut binderOut bs <> listOut funDep fds <> decs ds
  InstanceD o c t ds -> tag 8 <> maybeOut overlap o <> cxt_ c <> type_ t <> decs ds
  SigD n t -> tag 9 <> name n <> type_ t
  KiSigD n t -> tag 10 <> name n <> type_ t
  ForeignD (ImportF cc s e n t) -> tag 11 <> tag 0 <> callConv cc <> safety s <> string e <> name n <> type_ t
  ForeignD (ExportF cc e n t) -> tag 11 <> tag 1 <> callConv cc <> tag 0 <> string e <> name n <> type_ t
#if __GLASGOW_HASKELL__ >= 910
  InfixD (Fixity p dir) _ n -> tag 12 <> number p <> direction dir <> name n
  DefaultD ts -> tag 13 <> listOut type_ ts
#else
  InfixD (Fixity p dir) n -> tag 12 <> number p <> direction dir <> name n
  DefaultD ts -> tag 13 <> listOut type_ ts
#endif
  PragmaD p -> pragma p
  DataFamilyD n bs k -> tag 15 <> name n <> listOut binderOut bs <> maybeOut type_ k
  DataInstD c bs t k cons ders -> tag 16 <> cxt_ c <> maybeOut (listOut binderOut) bs <> type_ t <> maybeOut type_ k <> listOut con cons <> listOut deriv ders
  NewtypeInstD c bs t k co ders -> tag 17 <> cxt_ c <> maybeOut (listOut binderOut) bs <> type_ t <> maybeOut type_ k <> con co <> listOut deriv ders
  TySynInstD e -> tag 18 <> equation e
  OpenTypeFamilyD h -> tag 19 <> familyHead h
  ClosedTypeFamilyD h es -> tag 20 <> familyHead h <> listOut equation es
  RoleAnnotD n rs -> tag 21 <> name n <> listOut (word8Out . roleTag) rs
  StandaloneDerivD s c t -> tag 22 <> maybeOut strategy s <> cxt_ c <> type_ t
  DefaultSigD n t -> tag 23 <> name n <> type_ t
  PatSynD n as dir p -> tag 24 <> name n <> patSynArgs as <> patSynDir dir <> pat p
  PatSynSigD n t -> tag 25 <> name n <> type_ t
  ImplicitParamBindD s x -> tag 26 <> string s <> exp_ x
  where
    callConv cc = word8Out (case cc of CCall -> 0; CApi -> 1; Prim -> 2; StdCall -> 3; JavaScript -> 4)
    safety s = word8Out (case s of Safe -> 0; Unsafe -> 1; Interruptible -> 2)
    direction x = word8Out (case x of InfixL -> 0; InfixR -> 1; InfixN -> 2)
    funDep (FunDep a b) = listOut name a <> listOut name b
    overlap o = word8Out (case o of Overlappable -> 1; Overlapping -> 2; Overlaps -> 3; Incoherent -> 4)
    roleTag r = case r of NominalR -> 0; RepresentationalR -> 1; PhantomR -> 2; InferR -> 3
    patSynArgs a = case a of
      PrefixPatSyn ns -> tag 0 <> listOut name ns
      InfixPatSyn x y -> tag 1 <> listOut name [x, y]
      RecordPatSyn ns -> tag 2 <> listOut name ns
    patSynDir x = case x of
      Unidir -> tag 0
      ImplBidir -> tag 1
      ExplBidir cs -> tag 2 <> listOut clause_ cs

pragma :: Pragma -> Put
pragma p = case p of
  CompleteP ns t -> tag 14 <> listOut name ns <> maybeOut name t
  InlineP n i m ps -> tag 27 <> name n <> inline i <> word8Out (case m of ConLike -> 1; FunLike -> 0) <> phases ps
  OpaqueP n -> tag 28 <> name n
  SpecialiseP n t i ps -> tag 29 <> name n <> type_ t <> maybeOut inline i <> phases ps
  SpecialiseInstP t -> tag 30 <> type_ t
  RuleP s bs vs l r ps -> tag 31 <> string s <> maybeOut (listOut binderOut) bs <> listOut var vs <> exp_ l <> exp_ r <> phases ps
  AnnP t e -> tag 32 <> target t <> exp_ e
  LineP n f -> tag 33 <> number n <> string f
#if __GLASGOW_HASKELL__ >= 910
  SCCP n s -> tag 34 <> name n <> maybeOut string s
#endif
  where
    inline i = word8Out (case i of NoInline -> 0; Inline -> 1; Inlinable -> 2)
    phases ps = case ps of
      AllPhases -> tag 0
      FromPhase n -> tag 1 <> number n
      BeforePhase n -> tag 2 <> number n
    var v = case v of
      RuleVar n -> name n <> tag 0
      TypedRuleVar n t -> name n <> tag 1 <> type_ t
    target t = case t of
      ModuleAnnotation -> tag 0
      TypeAnnotation n -> tag 1 <> name n
      ValueAnnotation n -> tag 2 <> name n

strategy :: DerivStrategy -> Put
strategy s = case s of
  StockStrategy -> tag 1
  NewtypeStrategy -> tag 2
  AnyclassStrategy -> tag 3
  ViaStrategy t -> tag 4 <> type_ t

deriv :: DerivClause -> Put
deriv (DerivClause s c) = maybeOut strategy s <> cxt_ c

equation :: TySynEqn -> Put
equation (TySynEqn bs l r) = maybeOut (listOut binderOut) bs <> type_ l <> type_ r

familyHead :: TypeFamilyHead -> Put
familyHead (TypeFamilyHead n bs r inj) = name n <> listOut binderOut bs <> result <> maybeOut injective inj
  where
    result = case r of
      NoSig -> tag 0
      KindSig k -> tag 1 <> type_ k
      TyVarSig b -> tag 2 <> binderOut b
    injective (InjectivityAnn a bs') = name a <> listOut name bs'

con :: Con -> Put
con c = case c of
  NormalC n fs -> tag 1 <> name n <> listOut bang fs
  RecC n fs -> tag 2 <> name n <> listOut varBang fs
  InfixC a n b -> tag 3 <> bang a <> name n <> bang b
  ForallC bs cx x -> tag 4 <> listOut binderOut bs <> cxt_ cx <> con x
  GadtC ns fs t -> tag 5 <> listOut name ns <> listOut bang fs <> type_ t
  RecGadtC ns fs t -> tag 6 <> listOut name ns <> listOut varBang fs <> type_ t
  where
    bang (b, t) = bangOut b <> type_ t
    varBang (n, b, t) = name n <> bangOut b <> type_ t

bangOut :: Bang -> Put
bangOut (Bang u s) = word8Out (3 * unpack + strict)
  where
    unpack = case u of NoSourceUnpackedness -> 0; SourceNoUnpack -> 1; SourceUnpack -> 2
    strict = case s of NoSourceStrictness -> 0; SourceLazy -> 1; SourceStrict -> 2

-- ---------------------------------------------------------------------------------------------
-- Reading

data In = In
  { bytes :: B.ByteString
  , offset :: IORef Int
  , origins' :: IORef (Map.Map (B.ByteString, B.ByteString) (String, String))
    -- ^ The packages and modules of names seen so far, in this message and in others.
  , numbered :: Word64 -> Word64
    -- ^ The number of a new name, given the one in the message.
  , seen :: IORef (Map.Map Int Name)
  , seenOrigins :: IORef (Map.Map Int (String, String))
  }

newtype Get a = Get { runGet :: In -> IO a } deriving Functor

instance Applicative Get where
  pure x = Get (\_ -> pure x)
  (<*>) = ap

instance Monad Get where
  Get m >>= f = Get (\i -> m i >>= \x -> runGet (f x) i)

instance MonadIO Get where
  liftIO m = Get (const m)

input :: IORef (Map.Map (B.ByteString, B.ByteString) (String, String)) -> (Word64 -> Word64) -> B.ByteString -> IO In
input ms f b = (\at' -> In b at' ms f) <$> newIORef 0 <*> newIORef Map.empty <*> newIORef Map.empty

word8 :: Get Word8
word8 = Get $ \i -> do
  n <- readIORef (offset i)
  writeIORef (offset i) $! n + 1
  if n < B.length (bytes i) then pure (BU.unsafeIndex (bytes i) n) else throwIO (ErrorCall "message cut short")

bool :: Get Bool
bool = (/= 0) <$> word8

word64 :: Get Word64
word64 = go 0 0
  where
    go !shift !n = do
      b <- word8
      let n' = n .|. (fromIntegral (b .&. 127) `unsafeShiftL` shift)
      if b >= 128 then go (shift + 7) n' else pure n'

word :: Get Int
word = fromIntegral <$> word64

-- | What `fixed` writes.
eight :: Get Word64
eight = foldr (\b n -> n `unsafeShiftL` 8 .|. fromIntegral b) 0 <$> replicateM 8 word8

chunk :: Get B.ByteString
chunk = do
  n <- word
  Get $ \i -> do
    k <- readIORef (offset i)
    when (k + n > B.length (bytes i)) (throwIO (ErrorCall "message cut short"))
    writeIORef (offset i) $! k + n
    pure (B.take n (B.drop k (bytes i)))

str :: Get String
str = decoded <$> chunk

decoded :: B.ByteString -> String
decoded = decode . B.unpack
  where
    decode [] = []
    decode (a : as)
      | a < 0x80 = chr (fromIntegral a) : decode as
      | a < 0xE0, b : r <- as = make [a .&. 0x1F, b] : decode r
      | a < 0xF0, b : c : r <- as = make [a .&. 0x0F, b, c] : decode r
      | b : c : d : r <- as = make [a .&. 0x07, b, c, d] : decode r
      | otherwise = []
    make (x : xs) = chr (foldl (\n b -> n * 64 + fromIntegral (b .&. 0x3F)) (fromIntegral x) xs)
    make [] = '?'

listOf :: Get a -> Get [a]
listOf g = word >>= \n -> replicateM n g

maybeOf :: Get a -> Get (Maybe a)
maybeOf g = bool >>= \b -> if b then Just <$> g else pure Nothing

nameIn :: Get Name
nameIn = do
  k <- word
  if k > 0 then Get (\i -> (Map.! k) <$> readIORef (seen i)) else do
    occ <- OccName <$> str
    t <- word8
    n <- Name occ <$> case t of
      0 -> pure NameS
      1 -> NameQ . ModName <$> str
      2 -> word64 >>= \u -> Get (\i -> pure $! NameU (fromIntegral (numbered i u)))
      3 -> NameL . fromIntegral <$> word64
      4 -> global VarName
      5 -> global DataName
      6 -> global TcClsName
#if __GLASGOW_HASKELL__ >= 908
      _ -> origin >>= \(p, m) -> (\parent -> NameG (FldName parent) (PkgName p) (ModName m)) <$> str
#else
      _ -> origin >>= \(p, m) -> NameG VarName (PkgName p) (ModName m) <$ str
#endif
    Get (\i -> modifyIORef' (seen i) (\m -> Map.insert (Map.size m + 1) n m))
    pure n
  where
    global s = (\(p, m) -> NameG s (PkgName p) (ModName m)) <$> origin
    origin = do
      k <- word
      if k > 0 then Get (\i -> (Map.! k) <$> readIORef (seenOrigins i)) else do
        p <- chunk
        m <- chunk
        o <- Get $ \i -> do
          others <- readIORef (origins' i)
          let o = (decoded p, decoded m)
          maybe (o <$ writeIORef (origins' i) (Map.insert (p, m) o others)) pure (Map.lookup (p, m) others)
        o <$ Get (\i -> modifyIORef' (seenOrigins i) (\m -> Map.insert (Map.size m + 1) o m))

integerIn :: Get Integer
integerIn = word8 >>= \t -> case t of
  0 -> toInteger <$> word64
  1 -> negate . toInteger <$> word64
  2 -> read <$> str
  _ -> negate . read <$> str

typeIn :: Get Type
typeIn = word8 >>= \t -> case t of
  1 -> ForallT <$> listOf binder <*> listOf typeIn <*> typeIn
  2 -> ForallVisT <$> listOf binder <*> typeIn
  3 -> AppT <$> typeIn <*> typeIn
  4 -> AppKindT <$> typeIn <*> typeIn
  5 -> SigT <$> typeIn <*> typeIn
  6 -> VarT <$> nameIn
  7 -> ConT <$> nameIn
  8 -> PromotedT <$> nameIn
  14 -> TupleT <$> word
  15 -> UnboxedTupleT <$> word
  16 -> UnboxedSumT <$> word
  17 -> pure ArrowT
  18 -> pure MulArrowT
  19 -> pure EqualityT
  20 -> pure ListT
  21 -> PromotedTupleT <$> word
  22 -> pure PromotedNilT
  23 -> pure PromotedConsT
  24 -> pure StarT
  25 -> pure ConstraintT
  26 -> LitT <$> (word8 >>= \k -> case k of
    0 -> NumTyLit <$> integerIn
    1 -> StrTyLit <$> str
    _ -> CharTyLit . chr <$> word)
  27 -> pure WildCardT
  28 -> ImplicitParamT <$> str <*> typeIn
  _ -> bad "type" t

bad :: String -> Word8 -> Get a
bad what t = liftIO (throwIO (ErrorCall ("unknown " ++ what ++ " " ++ show t)))

binder :: Flag f => Get (TyVarBndr f)
binder = do
  f <- flagIn <$> word8
  n <- nameIn
  k <- maybeOf typeIn
  pure (maybe (PlainTV n f) (KindedTV n f) k)

info :: Get Info
info = word8 >>= \t -> case t of
  1 -> ClassI <$> dec <*> listOf dec
  2 -> ClassOpI <$> nameIn <*> typeIn <*> nameIn
  3 -> TyConI <$> dec
  4 -> FamilyI <$> dec <*> listOf dec
  5 -> PrimTyConI <$> nameIn <*> word <*> bool
  6 -> DataConI <$> nameIn <*> typeIn <*> nameIn
  7 -> PatSynI <$> nameIn <*> typeIn
  8 -> (\n x -> VarI n x Nothing) <$> nameIn <*> typeIn
  9 -> TyVarI <$> nameIn <*> typeIn
  _ -> bad "info" t

-- | The declarations that 'reify' returns.
dec :: Get Dec
dec = word8 >>= \t -> case t of
  3 -> (\c n bs k cons -> DataD c n bs k cons []) <$> listOf typeIn <*> nameIn <*> listOf binder <*> maybeOf typeIn <*> listOf conIn
  4 -> (\c n bs k co -> NewtypeD c n bs k co []) <$> listOf typeIn <*> nameIn <*> listOf binder <*> maybeOf typeIn <*> conIn
  5 -> TypeDataD <$> nameIn <*> listOf binder <*> maybeOf typeIn <*> listOf conIn
  6 -> TySynD <$> nameIn <*> listOf binder <*> typeIn
  7 -> ClassD <$> listOf typeIn <*> nameIn <*> listOf binder <*> listOf (FunDep <$> listOf nameIn <*> listOf nameIn) <*> listOf dec
  8 -> (\o c x -> InstanceD o c x []) <$> maybeOf overlap <*> listOf typeIn <*> typeIn
  9 -> SigD <$> nameIn <*> typeIn
  15 -> DataFamilyD <$> nameIn <*> listOf binder <*> maybeOf typeIn
  16 -> (\c bs x k cons -> DataInstD c bs x k cons []) <$> listOf typeIn <*> maybeOf (listOf binder) <*> typeIn <*> maybeOf typeIn <*> listOf conIn
  17 -> (\c bs x k co -> NewtypeInstD c bs x k co []) <$> listOf typeIn <*> maybeOf (listOf binder) <*> typeIn <*> maybeOf typeIn <*> conIn
  18 -> TySynInstD <$> eqn
  19 -> OpenTypeFamilyD <$> headIn
  20 -> ClosedTypeFamilyD <$> headIn <*> listOf eqn
  23 -> DefaultSigD <$> nameIn <*> typeIn
  _ -> bad "declaration" t
  where
    overlap = (\n -> [Overlappable, Overlapping, Overlaps, Incoherent] !! (fromIntegral n - 1)) <$> word8
    eqn = TySynEqn <$> maybeOf (listOf binder) <*> typeIn <*> typeIn
    headIn = TypeFamilyHead <$> nameIn <*> listOf binder <*> result <*> maybeOf (InjectivityAnn <$> nameIn <*> listOf nameIn)
    result = word8 >>= \k -> case k of
      0 -> pure NoSig
      1 -> KindSig <$> typeIn
      _ -> TyVarSig <$> binder

conIn :: Get Con
conIn = word8 >>= \t -> case t of
  1 -> NormalC <$> nameIn <*> listOf bang
  2 -> RecC <$> nameIn <*> listOf varBang
  3 -> InfixC <$> bang <*> nameIn <*> bang
  4 -> ForallC <$> listOf binder <*> listOf typeIn <*> conIn
  5 -> GadtC <$> listOf nameIn <*> listOf bang <*> typeIn
  _ -> RecGadtC <$> listOf nameIn <*> listOf varBang <*> typeIn
  where
    bang = (,) <$> bangIn <*> typeIn
    varBang = (,,) <$> nameIn <*> bangIn <*> typeIn
    bangIn = do
      (u, s) <- (`divMod` 3) . fromIntegral <$> word8
      pure (Bang ([NoSourceUnpackedness, SourceNoUnpack, SourceUnpack] !! u) ([NoSourceStrictness, SourceLazy, SourceStrict] !! s))

fixity :: Get Fixity
fixity = Fixity <$> word <*> ((\n -> [InfixL, InfixR, InfixN] !! fromIntegral n) <$> word8)

role :: Get Role
role = (\n -> [NominalR, RepresentationalR, PhantomR, InferR] !! fromIntegral n) <$> word8
