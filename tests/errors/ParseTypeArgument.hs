module ParseTypeArgument where

f :: forall a b. a -> b -> ()
f @a @(Maybe b) _ _ = ()
