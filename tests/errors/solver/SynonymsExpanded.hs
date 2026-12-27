-- flags: -fprint-expanded-synonyms
module SynonymsExpanded where

type Name = String
type Row = (Name, Int)

f :: Row -> Name
f r = r
