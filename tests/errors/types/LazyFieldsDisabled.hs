module LazyFieldsDisabled where

data T = MkT { lazy :: ~Int }
