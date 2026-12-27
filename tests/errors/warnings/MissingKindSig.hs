-- flags: -Wmissing-kind-signatures
module MissingKindSig where

data T f a = MkT (f a)

type S = Maybe

class C a
