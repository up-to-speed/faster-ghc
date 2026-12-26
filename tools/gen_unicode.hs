-- Writes src/lex/unicode.blood: what GHC's lexer makes of every character outside ASCII.
--   runghc tools/gen_unicode.hs > src/lex/unicode.blood
-- Run it with the GHC that fhc stands in for, since the answer depends on its Unicode version.
module Main (main) where

import Data.Bits (shiftL, (.|.))
import Data.Char (GeneralCategory (..), chr, generalCategory)
import Data.List (groupBy, intercalate)
import Data.Function (on)

-- As in adjustChar of GHC.Parser.Lexer, which doesn't tell ModifierLetter from NonSpacingMark.
-- The order is that of `Wide` in src/lex/lex.blood.
classOf :: Char -> Int
classOf c = case generalCategory c of
  UppercaseLetter -> 1
  TitlecaseLetter -> 1
  LowercaseLetter -> 2
  OtherLetter -> 2
  DecimalNumber -> 3
  LetterNumber -> 3
  OtherNumber -> 3
  ConnectorPunctuation -> 4
  DashPunctuation -> 4
  OtherPunctuation -> 4
  MathSymbol -> 4
  CurrencySymbol -> 4
  ModifierSymbol -> 4
  OtherSymbol -> 4
  Space -> 5
  SpacingCombiningMark -> 6
  EnclosingMark -> 6
  OpenPunctuation -> 6
  ClosePunctuation -> 6
  InitialQuote -> 6
  FinalQuote -> 6
  NonSpacingMark -> 7
  ModifierLetter -> 8
  _ -> 0

ranges :: [(Int, Int)]
ranges = [(i, k) | (i, k) : _ <- groupBy ((==) `on` snd) [(i, classOf (chr i)) | i <- [0x80 .. 0x10FFFF]]]

main :: IO ()
main = do
  putStr $ unlines
    [ "/// Made by tools/gen_unicode.hs."
    , "namespace fhc.lex"
    , ""
    , "/// Where each run of characters of one class starts, times 16, plus the class: the index of a"
    , "/// variant of `Wide`."
    , "const WIDE: [u32; " ++ show (length ranges) ++ "] = ["
    ]
  mapM_ (\r -> putStrLn ("    " ++ intercalate ", " [show (i `shiftL` 4 .|. k) | (i, k) <- r] ++ ",")) (chunks 12 ranges)
  putStrLn "]"
  where
    chunks _ [] = []
    chunks n xs = take n xs : chunks n (drop n xs)
