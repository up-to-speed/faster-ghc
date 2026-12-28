module Listed (tests) where

import Distribution.TestSuite
import Shapes (area)

tests :: IO [Test]
tests = pure [one "small" (area 2 3 == 6), one "large" (area 200 3 == 600)]
  where
    one title good = Test TestInstance
        { run = pure (Finished (if good then Pass else Fail "another area"))
        , name = title
        , tags = []
        , options = []
        , setOption = \_ _ -> Left "no options"
        }
