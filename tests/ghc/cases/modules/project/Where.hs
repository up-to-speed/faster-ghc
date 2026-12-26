module Where where
import GHC.Stack (HasCallStack)
first :: HasCallStack => [a] -> a
first (x : _) = x
first [] = error "empty"
partial :: Maybe Int -> Int
partial (Just n) = n
