module Term where
import GHC.Generics (Generic)
import Label

data Term
type Named = Label Term
instance Generic Term
