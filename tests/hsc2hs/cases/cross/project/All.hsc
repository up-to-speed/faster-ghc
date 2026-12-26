{-# LANGUAGE CPP #-}
module All where
#include <stdio.h>
#include <limits.h>
#include <errno.h>
#include <sys/types.h>
#include "all.h"
#define TWICE(x) ((x) * 2)
#undef NOTHING

import Foreign

a, b, c :: Int
a = #const EINTR
b = #{const TWICE(21)}; c = #const (-5)
z = #const 0
one = #const 1; mone = #const -1
t = #const -2
big = #const ULLONG_MAX
low = #const LLONG_MIN
high = #const LLONG_MAX
flag = #const (unsigned char) 300
t1 = undefined :: #type int
t2 = undefined :: #type unsigned long long
t3 = undefined :: #type float
t4 = undefined :: #type double
t5 = undefined :: #type char
t6 = undefined :: #{type size_t}
t7 = undefined :: #type void *
sz = #size struct pair
al = #alignment struct pair
of1 = #offset struct pair, second
pk = #peek struct pair, second
pk2 = #{peek struct pair, inner.deep}
po = #poke struct pair, first
pt = #ptr struct pair, second
#enum Errno, Errno, E2BIG, EACCES, EDOM, my_own_name = EPERM
#{enum Color, Color, RED_LIGHT, DARK_BLUE_SKY, x9_Y}
#{enum Int, , ONE_only}
#{enum   Maybe
   CInt, CInt   .  CInt
 , four = 4
 , five = (2 +
     5)
 }
#ifdef GREETING
yes = "greeting"
#else
yes = "none"
#endif
#if TWICE(2) == 5
no = #const TWICE(2)
#if 1
#endif
#elif TWICE(2) == 4
no = 4
#warning this is said
#else
no = 5
#endif
#ifndef GREETING
never = #const NOT_THERE
#ifdef X
#else
#endif
#endif
hash = a ## b
last = #const EINTR
