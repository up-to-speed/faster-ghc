module IllegalInferredTyVars where

class C a

instance forall {a} {b}. C (Either a b)
