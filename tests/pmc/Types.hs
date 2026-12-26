{-# LANGUAGE DataKinds, EmptyCase, GADTs, GHC2021, LambdaCase, MagicHash, PatternSynonyms, TypeFamilies, UndecidableInstances, UnliftedDatatypes, UnliftedNewtypes, ViewPatterns #-}
-- | Clauses that types rule out, and sets of constructors that other things than data types cover.
module Types where

import Data.Kind (Type)
import Data.Type.Equality ((:~:) (..), (:~~:) (..))
import Data.Void (Void, absurd)
import GHC.Exts (Int#, UnliftedType)

-- ---- GADTs and existential types ----

data Nat = Zero | Succ Nat

data Vec (n :: Nat) a where
  Nil :: Vec 'Zero a
  Cons :: a -> Vec n a -> Vec ('Succ n) a

safeHead :: Vec ('Succ n) a -> a
safeHead (Cons x _) = x

zipped :: Vec n a -> Vec n b -> Int
zipped Nil Nil = 0
zipped (Cons _ xs) (Cons _ ys) = 1 + zipped xs ys

impossible :: Vec 'Zero a -> Vec n b -> Vec ('Succ n) c -> Int
impossible Nil Nil (Cons _ Nil) = 1
impossible Nil (Cons _ (Cons _ _)) (Cons _ (Cons _ (Cons _ Nil))) = 2

data Expr a where
  Int :: Int -> Expr Int
  Bool :: Bool -> Expr Bool
  If :: Expr Bool -> Expr a -> Expr a -> Expr a
  Pair :: Expr a -> Expr b -> Expr (a, b)
  Fst :: (Show b, Eq b) => Expr (a, b) -> Expr a

eval :: Expr a -> a
eval (Int n) = n
eval (Bool b) = b
eval (If (Bool c) x y) = if c then eval x else eval y
eval (Pair x y) = (eval x, eval y)

bothInts :: Expr a -> Expr a -> a -> Bool
bothInts (Int 3) (Int _) 4 = True
bothInts (Bool _) (Int _) _ = False
bothInts (If _ _ _) (Pair _ _) (_, _) = False

data Some = forall a. (Show a, Ord a) => Some a !(Maybe a) | forall f. None !(f Int) [f Bool]
data Same a b where Same :: a ~ b => Same a b

some :: Some -> Some -> String
some (Some x (Just y)) _ | x < y = show x
some (Some _ Nothing) (Some y _) = show y

same :: Same a Int -> Same a b -> b -> Int
same Same Same 3 = 1
same Same Same n | n > 2 = 2

equal :: a :~: Bool -> a -> (a :~~: c) -> c -> Int
equal Refl True HRefl True = 1
equal Refl False _ _ = 2

noProof :: Int :~: Bool -> Int
noProof x = case x of {}

-- ---- Nothing there ----

data Empty
data Strict = Strict !Empty | Fine Empty | Deep !Strict !Bool
newtype Hidden = Hidden Void

nothing :: Either Void Int -> Either Empty Hidden -> Int
nothing (Right n) (Right (Hidden v)) = absurd v
nothing (Left v) _ = absurd v

strict :: Strict -> Int
strict (Fine _) = 1

strictMissing :: Maybe Strict -> Int
strictMissing (Just (Deep _ True)) = 1
strictMissing (Just (Strict _)) = 2

noClauses :: Hidden -> Int
noClauses = \case {}

-- ---- Families ----

type family Elem c where
  Elem [a] = a
  Elem (Maybe a) = a

type family Open a
type instance Open Int = Bool
type instance Open Bool = Elem [Maybe Char]

data family Table k :: Type -> Type
data instance Table Bool v = BoolTable v v | NoBools
newtype instance Table Int v = IntTable [v]
data instance Table [k] v where
  Leaf :: Table [Bool] v
  Node :: Table k v -> Table [k] v

elems :: Elem [Bool] -> Elem (Maybe (Elem [Ordering])) -> Int
elems True LT = 1
elems False _ = 2
elems _ GT = 3

open :: Open Int -> Open Bool -> Int
open True (Just 'c') = 1
open _ Nothing = 2

stuck :: (a ~ Int, b ~ a) => Open b -> c -> Open c -> Int
stuck True _ _ = 1

tables :: Table Bool v -> Table Int v -> Table [Int] v -> Int
tables NoBools (IntTable []) (Node _) = 1
tables (BoolTable _ _) (IntTable [_]) _ = 2

-- ---- Pattern synonyms ----

pattern Two :: a -> b -> (a, b)
pattern Two x y = (x, y)
{-# COMPLETE Two #-}

pattern Empty_ :: [a]
pattern Empty_ <- (null -> True)
pattern Front :: a -> [a] -> [a]
pattern Front x xs = x : xs
{-# COMPLETE Empty_, Front #-}
{-# COMPLETE Front, [] :: [] #-}

pattern Small, Big :: (Ord a, Num a) => a
pattern Small <- ((< 10) -> True)
pattern Big <- ((>= 10) -> True)
{-# COMPLETE Small, Big :: Int #-}

pattern Shown :: () => Show a => a -> Some
pattern Shown x <- Some x _

synonyms :: (Bool, Bool) -> [Int] -> Int -> Integer -> Int
synonyms (Two True _) Empty_ Small _ = 1
synonyms (Two False _) (Front _ _) Big Small = 2
synonyms (Two _ True) _ _ Big = 3
synonyms (Two _ _) [] Small Small = 4

shown :: Some -> String
shown (Shown x) = show x
shown (None _ []) = ""
shown (Shown _) = "again"

-- ---- Unlifted and strict types ----

type Number :: UnliftedType
data Number = One | Many Int# | Never !Empty

newtype Raw = Raw Int#

unlifted :: Number -> Raw -> Maybe Int -> Int
unlifted One (Raw 1#) !_ = 1
unlifted (Many 2#) (Raw _) (Just _) = 2
unlifted One (Raw _) _ = 3

higher :: (forall a. a -> Maybe a) -> Maybe (Maybe Bool) -> Int
higher f (f -> Just (Just (Just True))) = 1
higher _ (Just Nothing) = 2
