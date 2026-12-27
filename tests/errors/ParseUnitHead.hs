module ParseUnitHead where

newtype Id a = Id { runId :: a }

data () (f :: Type -> Type) a = Comp (f a)
