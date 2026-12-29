module RecordNames where

data User = User { userName :: String, userAge :: Int }

older :: User -> User
older u = u { usrAge = userAge u + 1 }

new :: User
new = User { userNme = "x", userAge = 3 }

shown :: User -> String
shown User { userNam = n } = n

twice :: User
twice = User { userName = "a", userName = "b", userAge = 3 }
