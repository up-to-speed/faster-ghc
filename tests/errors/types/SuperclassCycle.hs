module SuperclassCycle where

class D a => C a
class C a => D a
