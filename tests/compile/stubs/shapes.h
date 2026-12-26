#pragma once
struct shape { double a, b; };
static double area(struct shape *s) { return s->a * s->b; }
