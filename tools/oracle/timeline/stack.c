// What GHC is evaluating at the moment: the functions on the Haskell stack that will go on once the thing being looked at is there, the innermost first.
#include <dlfcn.h>
#include <stdio.h>
#include "Rts.h"

// A place in GHC's code: the library and how far into it. `stack.py` finds the functions there.
static void name_of(FILE *out, const char *what, const void *address) {
    Dl_info at;
    if (dladdr(address, &at)) fprintf(out, "\tstack\t%s %lx %s\n", what, (unsigned long)((const char *)address - (const char *)at.dli_fbase), at.dli_fname);
    else fprintf(out, "\tstack\t%s ?\n", what);
}

void print_stack(StgTSO *tso, const char *file, int frames) {
    FILE *out = fopen(file, "a");
    if (!out) return;
    StgStack *stack = tso->stackobj;
    StgPtr sp = stack->sp;
    for (int i = 0; i < frames; i++) {
        StgClosure *frame = (StgClosure *)sp;
        const StgInfoTable *info = frame->header.info;
        switch (get_ret_itbl(frame)->i.type) {
        case STOP_FRAME: fclose(out); return;
        case UNDERFLOW_FRAME:
            stack = ((StgUnderflowFrame *)sp)->next_chunk;
            sp = stack->sp;
            continue;
        case UPDATE_FRAME: name_of(out, "thunk", UNTAG_CLOSURE(((StgUpdateFrame *)sp)->updatee)->header.info); break;
        default: name_of(out, "in", info);
        }
        sp += stack_frame_sizeW(frame);
    }
    fclose(out);
}
