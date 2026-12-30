// Variables that each thread has for itself: with a first value and without, and one of another file.
#include <pthread.h>
#include <stdio.h>
_Thread_local int here = 3;
_Thread_local long many[5];
static _Thread_local char name[16] = "main";
extern _Thread_local double elsewhere;
double *of_other(void);

static void *work(void *x) {
    here += (int)(long)x;
    many[4] = here;
    name[0] = 'M';
    elsewhere += here;
    printf("%d %ld %s %g %d\n", here, many[4], name, elsewhere, &elsewhere == of_other());
    return 0;
}

int main(void) {
    here = 10;
    for (long i = 1; i < 4; i++) {
        pthread_t t;
        pthread_create(&t, 0, work, (void *)i);
        pthread_join(t, 0);
    }
    printf("%d %ld %s %g\n", here, many[4], name, elsewhere);
    return 0;
}
