{-# LANGUAGE TemplateHaskellQuotes, TypeFamilies #-}
module QuotedFamily where

import Language.Haskell.TH

open :: Q [Dec]
open = [d| type family F a where { F Int = Bool } |]

abstract :: Q [Dec]
abstract = [d| type family G a b = r where { .. } |]
