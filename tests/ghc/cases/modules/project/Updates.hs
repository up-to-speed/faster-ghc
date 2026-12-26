module Updates where
data T = T { a :: Int, b :: [T], c :: !Int } | U { a :: Int }
ok :: T -> Bool
ok T{} = True
ok _ = False
assert' :: Bool -> a -> a
assert' _ x = x
f :: T -> Int -> T
f t k = assert' (ok t) $ let t' = t { a = k, b = g t' } in t'
g :: T -> [T]
g t = [t]
