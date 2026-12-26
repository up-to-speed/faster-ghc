{-# LANGUAGE MagicHash, UnboxedTuples, TypeFamilies, GADTs, RankNTypes, KindSignatures, DataKinds, PolyKinds, TypeOperators, StandaloneDeriving, StandaloneKindSignatures, DatatypeContexts, ExistentialQuantification, DeriveAnyClass, UnboxedSums #-}
module Classes where
import GHC.Exts
import GHC.Word
import GHC.Int
import Data.Kind

data E0
data E1 = E1
data E2 = E2a | E2b
data E9 = A1 | A2 | A3 | A4 | A5 | A6 | A7 | A8 | A9
data P = P Int Char
data P1 = P1 Int
data P3 a b = P3 a b (a, b) deriving ()
data R = R { rx :: Int, ry' :: Char, (%%) :: Bool }
data R0 = R0 {}
data Mix a = M0 | M1 a | M2 { m2 :: a, (<+>) :: Int } | a :*: Int | Mix a :# [a] | M5 | Int `Inf` a | (:%) Int Int | M6# Int
infixl 5 :*:
infixr 3 :#
infix 7 `Inf`
infixl 2 :%
data U = U Int# Char# Double# Float# Word# Addr# | V Int# | W
data U8 = U8 Int8# Int16# Int32# Word8# Word16# Word32# Int64# Word64#
data U1 = U1 Int# | U1b
data Opsy = (:<) | (:>) | Opsy :<> Opsy | Opsy :<>: Opsy
data N9 = N1 | N2 Int | N3 | N4 Int Int | N5 | N6 | N7 | N8 | N9 | N10 | N11
newtype Id a = Id a
newtype Rn a = Rn { unRn :: a }
newtype Comp f g a = Comp (f (g a))
data Fn a = Fn (Int -> a) ((a -> Int) -> a) [Maybe a]
data Tu a = Tu (a, Int, a) ([a], (Int, a)) | Tv (Int, Int) (Maybe (Int, a)) (Either Int (a, a))
data Ub a = Ub (# a, Int #)
data Ph a = Ph Int | Ph2
data Ph0 a
data Fo a = Fo (forall b. b -> a) | Fp (forall b. [b] -> Int)
data Many a b c = Many a b c [c] (b, c) (Maybe [c]) | Few | One c | Two c c | Three c c c | Four c c c c a
data Big = Big Int Int Int Int Int Int Int Int Int Int Int Int Int
data Ex = forall a. Show a => Ex a | Ey Int
data G a where { GI :: Int -> G Int ; GB :: Bool -> G Bool ; GA :: a -> G a }
data V n where { VN :: V 0 ; VC :: Int -> V 1 }
data family DF a
data instance DF Int = DI Int | DI2 
data instance DF [a] = DL a [a]
newtype instance DF Bool = DB Bool
data family DG a b
data instance DG Int b = DG1 b | DG2 [b] Int
newtype instance DG [a] b = DG3 (a, b)
data (Eq a) => Ctx a = Ctx a a
type S = [Int]
type family Fam a where { Fam a = Maybe a }
data Sy a = Sy S (Fam a) (Fam Int)
data Prx (a :: k) = Prx
data HK f = HK (f Int) | HK2
data HK2 f a = HKa (f a) | HKb (f (f a))
newtype Flip p a b = Flip (p b a)
data T4 = T4 (Int, Int, Int, Int) (# Int, Int #)
data Strict a = Strict !Int !a {-# UNPACK #-} !Int a
data Sel = Sel { a :: Int, b :: Int, k# :: Int, z :: Int }
class C a where { c1 :: a -> Int ; c2 :: Eq b => b -> a -> [a]; c3 :: forall b. (b -> a) -> a }
newtype NC = NC Int
