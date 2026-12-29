module Term where
-- `Binding` and `Unfolding` mention `Term` only through `Id`, so they are checked before it: until then the `hs-boot` file tells what `Term` is.
import GHC.Generics (Generic)
import Label (Label (..))
import {-# SOURCE #-} Sort (Sort)
import Variable (Variable, Id, Name)

data Term
  = Var !Id
  | Lam !Id Term
  | Let !(Binding Term) Term
  | Case !Term !Sort [Alt]
  | Prim !Unfolding
  deriving (Show, Generic)

data Unfolding = NoUnfolding | Unfolding !Id
  deriving (Show, Generic)

type Named = Label Term
type Alt = (Pattern, Term)

data Binding a = One Id a | Many [(Id, a)]
  deriving (Show, Generic, Functor)

data Pattern = Constructor [Name] [Id] | Default
  deriving (Show, Generic)
