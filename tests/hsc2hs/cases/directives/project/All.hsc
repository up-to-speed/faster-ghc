{-# LANGUAGE CPP #-}
module All where
#include <stdio.h>
#include <limits.h>
#include <errno.h>
#include <sys/types.h>
#include "all.h"
#define TWICE(x) ((x) * 2)
#undef NOTHING
#let mask n = "0x%08lx", (unsigned long) (n)
#let two a, b = "%d and %d", (int) (a), (int) (b)
#let many x = "%s", \
   #x

import Foreign

a, b, c :: Int
a = #const EINTR
b = #{const TWICE(21)}; c = #const (-5)
big = #const ULLONG_MAX
low = #const LLONG_MIN
flag = #const (unsigned char) 300
s = #const_str GREETING
s2 = #{const_str "tab\there \"quoted\" back\\slash \1771 end\n"}
s3 = #const_str ""
t1 = undefined :: #type int
t2 = undefined :: #type unsigned long long
t3 = undefined :: #type float
t4 = undefined :: #type double
t5 = undefined :: #type char
t6 = undefined :: #{type size_t}
t7 = undefined :: #type long double
sz = #size struct pair
al = #alignment struct pair
of1 = #offset struct pair, second
pk = #peek struct pair, second
pk2 = #{peek struct pair, inner.deep}
po = #poke struct pair, first
pt = #ptr struct pair, second
m = #mask 255
tt = #{two 1, 2}
mm = #{many hello world}
#enum Errno, Errno, E2BIG, EACCES, EDOM, my_own_name = EPERM
#{enum Color, Color, RED_LIGHT, DARK_BLUE_SKY, x9_Y}
#{enum Int, , ONE_only}
#{enum CInt, CInt
 , four = 4
 , five = (2,
     5)
 }
#ifdef GREETING
yes = "greeting"
#else
yes = "none"
#endif
#if TWICE(2) == 5
no = #const TWICE(2)
#elif TWICE(2) == 4
no = 4
#else
no = 5
#endif
#ifndef GREETING
never = #const NOT_THERE
#endif
hash = a ## b
op = x ## y + (#) + '#' + "#const EINTR"
-- a comment with #const EINTR in it
{- another #{const EINTR} {- nested #const EINTR -} -}
str = "a string with \" #{const EINTR}"
char = '"'
prime' = 'a'
last = #const EINTR
