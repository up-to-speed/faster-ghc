static _Thread_local char unused[100];
_Thread_local double elsewhere = 0.5;
double *of_other(void) { return unused[7] ? 0 : &elsewhere; }
