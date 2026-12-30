-- `*` is the kind of types and no name, which GHC sees before it looks at the keyword.
module ParseStarNoName where
import GHC.TypeLits hiding (type (*))
