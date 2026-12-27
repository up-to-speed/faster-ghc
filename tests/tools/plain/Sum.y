{
module Main (main) where
}

%name total
%tokentype { Int }
%error { const (error "no sum") }

%token n { $$ }

%%

Sum : Sum n { $1 + $2 }
    | n     { $1 }

{
main :: IO ()
main = print (total [1, 2, 3])
}
