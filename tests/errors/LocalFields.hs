{-# LANGUAGE RecordWildCards, NamedFieldPuns #-}
module LocalFields where

data Grammar = Grammar { rules :: Int, other :: Bool }

update :: Grammar -> Grammar
update g@(Grammar {..}) = g { rules = succ Rules }

renamed :: Grammar -> Int
renamed Grammar { rules = rulez, .. } = Rulez + others

pun :: Int -> Grammar -> Int
pun ruler Grammar { rules } = rulers + rule

make :: Int -> Grammar
make rules = Grammar { other = True, rules = ruless, .. }
