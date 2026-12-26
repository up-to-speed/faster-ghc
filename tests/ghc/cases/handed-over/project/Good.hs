module Good where
data T = L | N T Int T
size :: T -> Int
size L = 0
size (N a _ b) = size a + 1 + size b
