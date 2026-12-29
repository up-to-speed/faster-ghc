module Parser where

import Control.Applicative
import Data.Char

newtype Parser a = Parser { runParser :: String -> Maybe (a, String) }

instance Functor Parser where
  fmap f (Parser p) = Parser $ \s -> case p s of
    Nothing -> Nothing
    Just (a, rest) -> Just (rest, f a)

instance Applicative Parser where
  pure x = Parser (\s -> (x, s))
  Parser pf <*> Parser pa = Parser $ \s -> do
    (f, r1) <- pf s
    (a, r2) <- pa r1
    return (f a)

instance Alternative Parser where
  empty = Nothing
  Parser a <|> Parser b = Parser $ \s -> a s <|> b

char :: Char -> Parser Char
char c = Parser f
  where
    f (x : xs) | x == c = Just (c, xs)
    f [] = Nothing

number :: Parser Int
number = some (satisfy isDigit)

satisfy :: (Char -> Bool) -> Parser Char
satisfy p = Parser $ \(x : xs) -> if p then Just (x, xs) else Nothing

expr :: Parser Int
expr = (+) <$> number <* char '+' <*> char '1'

list :: Parser [Int]
list = char '[' *> many number <* string "]"

string :: String -> Parser String
string = mapM_ char
