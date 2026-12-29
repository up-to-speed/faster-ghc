module TextMistakes where

import qualified Data.ByteString as B
import qualified Data.ByteString.Char8 as C
import qualified Data.Text as T
import qualified Data.Text.Encoding as T
import qualified Data.Text.IO as T
import Data.Text (Text)

title :: Text
title = "title"

hello :: Text -> Text
hello name = T.pack "hello " ++ name

size :: Text -> Int
size t = length t

encoded :: Text -> B.ByteString
encoded t = C.pack t

decoded :: B.ByteString -> String
decoded b = T.decodeUtf8 b

joined :: [Text] -> Text
joined ts = T.intercalate ", " ts

shown :: Int -> Text
shown n = show n

parts :: Text -> [Text]
parts t = T.splitOn ',' t

put :: String -> IO ()
put s = T.putStrLn s

lower :: Text -> Text
lower = map T.toLower

empty :: Text -> Bool
empty t = t == ""
