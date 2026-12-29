module RecordMistakes where

data User = User
  { userName :: String
  , userAge :: Int
  , userMail :: Maybe String
  } deriving (Show, Eq)

data Team = Team { members :: [User], lead :: User }

young :: User -> User
young u = u { userAge = "3" }

nameless :: User
nameless = User { userAge = 3, userMail = Nothing }

rename :: String -> User -> User
rename n u = u { userName = n, userMail = n }

mailOf :: Team -> String
mailOf t = userMail (lead t)

oldest :: Team -> Int
oldest t = maximum (map userAge (lead t))

addMember :: User -> Team -> Team
addMember u t = t { members = u : members }

made :: User
made = User "a" "b" Nothing

short :: User
short = User "a" 3

nested :: Team -> Team
nested t = t { lead = (lead t) { members = [] } }
