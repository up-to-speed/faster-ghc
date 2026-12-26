#!/usr/bin/env python3
"""Writes a Haskell project to measure builds with: project.py DIRECTORY [MODULES]

A library of MODULES ordinary modules (60) that import each other in layers, a few modules with Template Haskell
splices, and a program. Everything follows from a fixed seed, so two runs write the same files.
"""
import os
import random
import sys


def module(i, r):
    """One ordinary module: types, records, a class with instances, and functions over them."""
    before = sorted(r.sample(range(i), min(i, 3)))
    cons = r.randint(3, 9)
    fields = r.randint(3, 8)
    out = []
    p = out.append
    cpp = i % 8 == 1
    p('{-# LANGUAGE %sLambdaCase #-}' % ('CPP, ' if cpp else ''))
    p('-- | Module %d of a project that only exists to be compiled.' % i)
    if i % 3 == 0:
        p('module Speed.M%d where' % i)
    else:
        p('module Speed.M%d' % i)
        p('  ( T%d (..), Config%d (..), Wrap%d (..), Measure%d (..)' % (i, i, i, i))
        p('  , size%d, eval%d, rename%d, number%d, config%d, render%d, table%d, parse%d' % ((i,) * 8))
        p('  ) where')
    p('')
    p('import Control.Monad.State')
    p('import Data.Char (isAlpha, isDigit, isSpace, toUpper)')
    p('import Data.List (foldl\', intercalate, sortBy)')
    p('import Data.Map.Strict (Map)')
    p('import qualified Data.Map.Strict as Map')
    p('import Data.Maybe (fromMaybe, mapMaybe)')
    p('import Data.Ord (comparing)')
    for b in before:
        p('import Speed.M%d (T%d (..), Measure%d (..), size%d, render%d)' % ((b,) * 5))
    if cpp:
        p('#if __GLASGOW_HASKELL__ >= 800 && !defined(SPEED_OLD)')
        p('import Data.Kind (Type)')
        p('#endif')
        p('')
        p('#ifdef SPEED_OLD')
        p('type Unary%d = * -> *' % i)
        p('#else')
        p('type Unary%d = Type -> Type' % i)
        p('#endif')
    p('')
    p('data T%d' % i)
    p('  = Leaf%d Int' % i)
    p('  | Name%d String' % i)
    p('  | Pair%d T%d T%d' % (i, i, i))
    p('  | Many%d [T%d]' % (i, i))
    p('  | Bind%d { bound%d :: String, body%d :: T%d }' % (i, i, i, i))
    for c in range(cons):
        p('  | Op%d_%d T%d %s' % (i, c, i, r.choice(['Int', 'Bool', 'String', '(Maybe Int)', 'T%d' % i])))
        out[-1] = out[-1].rstrip()
    for b in before:
        p('  | From%d_%d T%d' % (i, b, b))
    p('  deriving (Eq, Ord, Show)')
    p('')
    p('data Config%d = Config%d' % (i, i))
    for f in range(fields):
        p('  %s field%d_%d :: %s' % ('{' if f == 0 else ',', i, f, ['Int', 'String', 'Bool', '[Int]', 'Maybe String', 'Map String Int', '(Int, String)', '!Double'][f]))
    p('  } deriving (Eq, Show)')
    p('')
    p('newtype Wrap%d a = Wrap%d { unwrap%d :: a } deriving (Eq, Ord, Show)' % (i, i, i))
    p('')
    p('instance Functor Wrap%d where fmap f (Wrap%d a) = Wrap%d (f a)' % (i, i, i))
    p('instance Applicative Wrap%d where' % i)
    p('  pure = Wrap%d' % i)
    p('  Wrap%d f <*> Wrap%d a = Wrap%d (f a)' % (i, i, i))
    p('instance Monad Wrap%d where Wrap%d a >>= f = f a' % (i, i))
    p('')
    p('-- | Things with a size and a short description.')
    p('class Measure%d a where' % i)
    p('  measure%d :: a -> Int' % i)
    p('  measure%d = length . describe%d' % (i, i))
    p('  describe%d :: a -> String' % i)
    p('')
    p('instance Measure%d Int where' % i)
    p('  measure%d n = if n < 0 then 1 + measure%d (negate n) else length (show n)' % (i, i))
    p('  describe%d = show' % i)
    p('instance Measure%d Bool where describe%d b = if b then "yes" else "no"' % (i, i))
    p('instance Measure%d a => Measure%d [a] where' % (i, i))
    p('  measure%d = foldl\' (\\n x -> n + measure%d x) 0' % (i, i))
    p('  describe%d xs = "[" ++ intercalate ", " (map describe%d xs) ++ "]"' % (i, i))
    p('instance (Measure%d a, Measure%d b) => Measure%d (a, b) where' % (i, i, i))
    p('  describe%d (a, b) = describe%d a ++ " and " ++ describe%d b' % (i, i, i))
    p('instance Measure%d a => Measure%d (Maybe a) where' % (i, i))
    p('  describe%d = maybe "nothing" describe%d' % (i, i))
    p('instance Measure%d T%d where' % (i, i))
    p('  measure%d = size%d' % (i, i))
    p('  describe%d = render%d 0' % (i, i))
    p('')
    p('size%d :: T%d -> Int' % (i, i))
    p('size%d = \\case' % i)
    p('  Leaf%d n | n > 100 -> 2' % i)
    p('          | otherwise -> 1')
    p('  Name%d s -> length s' % i)
    p('  Pair%d a b -> size%d a + size%d b + 1' % (i, i, i))
    p('  Many%d ts -> sum (map size%d ts) + 1' % (i, i))
    p('  Bind%d { bound%d = x, body%d = t } -> length x + size%d t' % (i, i, i, i))
    for c in range(cons):
        p('  Op%d_%d t _ -> size%d t + %d' % (i, c, i, r.randint(1, 9)))
    for b in before:
        p('  From%d_%d t -> size%d t' % (i, b, b))
    p('')
    p('-- | The value of a term, or what is wrong with it.')
    p('eval%d :: Map String Int -> T%d -> Either String Int' % (i, i))
    p('eval%d env term = case term of' % i)
    p('  Leaf%d n -> Right n' % i)
    p('  Name%d x -> maybe (Left ("unknown name " ++ show x)) Right (Map.lookup x env)' % i)
    p('  Pair%d (Leaf%d 0) b -> eval%d env b' % (i, i, i))
    p('  Pair%d a b -> do' % i)
    p('    x <- eval%d env a' % i)
    p('    y <- eval%d env b' % i)
    p('    if y == 0 then Left "a zero" else pure (x * %d + y `div` 2)' % r.randint(2, 99))
    p('  Many%d ts -> sum <$> mapM (eval%d env) ts' % (i, i))
    p('  Bind%d x t -> eval%d (Map.insert x (Map.size env) env) t' % (i, i))
    for c in range(cons):
        p('  Op%d_%d t _' % (i, c))
        p('    | size%d t > %d -> (+ %d) <$> eval%d env t' % (i, r.randint(2, 50), r.randint(1, 1000), i))
        p('    | otherwise -> Left "%s"' % r.choice(['too small', 'not enough', 'missing', 'empty']))
    for b in before:
        p('  From%d_%d t -> Right (measure%d t)' % (i, b, b))
    p('')
    p('-- | Gives every bound name a number.')
    p('rename%d :: T%d -> State (Int, Map String String) T%d' % (i, i, i))
    p('rename%d term = case term of' % i)
    p('  Name%d x -> gets (Name%d . fromMaybe x . Map.lookup x . snd)' % (i, i))
    p('  Pair%d a b -> Pair%d <$> rename%d a <*> rename%d b' % (i, i, i, i))
    p('  Many%d ts -> Many%d <$> traverse rename%d ts' % (i, i, i))
    p('  Bind%d x t -> do' % i)
    p('    (n, seen) <- get')
    p('    let y = x ++ "_" ++ show n')
    p('    put (n + 1, Map.insert x y seen)')
    p('    t\' <- rename%d t' % i)
    p('    modify (\\(m, _) -> (m, seen))')
    p('    return Bind%d { bound%d = y, body%d = t\' }' % (i, i, i))
    for c in range(cons):
        p('  Op%d_%d t x -> (\\t\' -> Op%d_%d t\' x) <$> rename%d t' % (i, c, i, c, i))
    p('  _ -> return term')
    p('')
    p('number%d :: String -> Int' % i)
    p('number%d s = case s of' % i)
    for w in r.sample(['zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten', 'twenty', 'dozen'], 8):
        p('  "%s" -> %d' % (w, r.randint(0, 99)))
    p('  c : rest | isDigit c -> fromEnum c - 48 + 10 * number%d rest' % i)
    p('  _ -> -1')
    p('')
    p('config%d :: Config%d' % (i, i))
    p('config%d = Config%d' % (i, i))
    for f in range(fields):
        p('  %s field%d_%d = %s' % ('{' if f == 0 else ',', i, f, [str(r.randint(0, 999)), '"text %d"' % i, 'True', '[1, %d .. 9]' % r.randint(2, 3), 'Just "x"', 'Map.fromList [("a", 1), ("b", %d)]' % i, '(%d, "y")' % i, '2.5'][f]))
    p('  }')
    p('')
    p('render%d :: Int -> T%d -> String' % (i, i))
    p('render%d depth term = indent ++ go term' % i)
    p('  where')
    p('    indent = replicate (2 * depth) \' \'')
    p('    go (Leaf%d n) = show n' % i)
    p('    go (Name%d x) = map toUpper x' % i)
    p('    go (Pair%d a b) = "(" ++ go a ++ " " ++ go b ++ ")"' % i)
    p('    go (Many%d ts) = concat [ "\\n" ++ render%d (depth + 1) t | t <- ts, size%d t > 0 ]' % (i, i, i))
    p('    go (Bind%d x t) = "\\\\" ++ x ++ " -> " ++ go t' % i)
    for c in range(cons):
        p('    go (Op%d_%d t x) = "op%d " ++ go t ++ " " ++ show x' % (i, c, c))
    for b in before:
        p('    go (From%d_%d t) = render%d depth t' % (i, b, b))
    p('')
    p('table%d :: [(String, T%d)] -> [(String, Int, Int)]' % (i, i))
    p('table%d rows =' % i)
    p('  [ (name, size, rank)')
    p('  | (rank, (name, size)) <- zip [1 ..] (sortBy (comparing snd <> comparing fst) sizes)')
    p('  , not (all isSpace name)')
    p('  ]')
    p('  where')
    p('    sizes = mapMaybe keep rows')
    p('    keep (name, t)')
    p('      | size%d t > limit = Nothing' % i)
    p('      | otherwise = Just (name, size%d t)' % i)
    p('    limit = %d :: Int' % r.randint(100, 9999))
    p('')
    p('-- | Reads words and numbers; what it can\'t read stays in the second part.')
    p('parse%d :: String -> (Maybe T%d, String)' % (i, i))
    p('parse%d input = case dropWhile isSpace input of' % i)
    p('  \'(\' : rest ->')
    p('    let (first, more) = parse%d rest' % i)
    p('        (second, end) = parse%d more' % i)
    p('    in case dropWhile isSpace end of')
    p('         \')\' : after -> (Pair%d <$> first <*> second, after)' % i)
    p('         other -> (Nothing, other)')
    p('  text@(c : _)')
    p('    | isDigit c, (digits, rest) <- span isDigit text -> (Just (Leaf%d (read digits)), rest)' % i)
    p('    | isAlpha c, (word, rest) <- span isAlpha text -> (Just (Name%d word), rest)' % i)
    p('  text -> (Nothing, text)')
    p('')
    p('uses%d :: [Int]' % i)
    p('uses%d = [measure%d (3 :: Int, [True, False]), number%d "ten", length (table%d [])%s]' % (i, i, i, i, ''.join(', length (render%d 0 undefined)' % b for b in before)))
    return '\n'.join(out) + '\n'


DERIVE = '''{-# LANGUAGE TemplateHaskell #-}
-- | Makes functions from a type's declaration.
module Speed.Derive (constructors) where

import Language.Haskell.TH

-- | @name :: T -> String@ for a type @T@: the name of a value's constructor.
constructors :: String -> Name -> Q [Dec]
constructors function ty = do
  info <- reify ty
  let cons = case info of
        TyConI (DataD _ _ _ _ cs _) -> cs
        _ -> []
      nameOf con = case con of
        NormalC n fs -> (n, length fs)
        RecC n fs -> (n, length fs)
        _ -> error "constructors: not a plain constructor"
      f = mkName function
      clauseFor (n, count) = clause [conP n (replicate count wildP)] (normalB (stringE (nameBase n))) []
  sig <- sigD f (appT (appT arrowT (conT ty)) (conT ''String))
  body <- funD f (map (clauseFor . nameOf) cons)
  return [sig, body]
'''


def splice(k, of):
    return '''{-# LANGUAGE TemplateHaskell #-}
module Speed.Splice%d where

import Speed.Derive
%s

%s
''' % (k, '\n'.join('import Speed.M%d (T%d (..))' % (i, i) for i in of), '\n'.join('$(constructors "constructor%d" \'\'T%d)' % (i, i) for i in of))


def main():
    root = sys.argv[1]
    count = int(sys.argv[2]) if len(sys.argv) > 2 else 60
    r = random.Random(1)
    os.makedirs(root + '/src/Speed')
    os.makedirs(root + '/exe')

    def put(name, text):
        with open(os.path.join(root, name), 'w') as f:
            f.write(text)

    names = ['Speed.M%d' % i for i in range(count)]
    for i in range(count):
        put('src/Speed/M%d.hs' % i, module(i, r))
    put('src/Speed/Derive.hs', DERIVE)
    splices = max(1, count // 15)
    for k in range(splices):
        put('src/Speed/Splice%d.hs' % k, splice(k, [k * 15 + j for j in range(4) if k * 15 + j < count]))
    names += ['Speed.Derive'] + ['Speed.Splice%d' % k for k in range(splices)]
    put('exe/Main.hs', 'module Main where\n\nimport Speed.M0 (T0 (..))\nimport Speed.M%d\nimport Speed.Splice0\n\nmain :: IO ()\nmain = do\n  print (size%d (Leaf%d 1))\n  putStrLn (constructor0 (Leaf0 1))\n' % ((count - 1,) * 3))
    put('cabal.project', 'packages: .\n')
    put('speed.cabal', '''cabal-version: 2.4
name: speed
version: 0.1

common shared
  default-language: Haskell2010
  build-depends: base, containers, mtl

library
  import: shared
  hs-source-dirs: src
  build-depends: template-haskell
  exposed-modules:
    %s

executable speed
  import: shared
  hs-source-dirs: exe
  main-is: Main.hs
  build-depends: speed
''' % '\n    '.join(names))
    # What `fhc.speed.main` compiles: the ordinary modules, each after those it imports.
    put('flags', '--unit base --unit containers --unit mtl --unit transformers\n-XHaskell2010\n')
    put('modules', '@%s/flags\n' % root + ''.join('%s/src/Speed/M%d.hs\n' % (root, i) for i in range(count)))


main()
