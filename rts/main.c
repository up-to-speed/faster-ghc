/* A program's `main`: starts GHC's runtime system on `Main.main`.
 *
 * Two macros stand for GHC's options `-rtsopts=some` and `"-with-rtsopts=-N2 -A2m"`:
 *     cc -c -DFHC_RTSOPTS=RtsOptsSafeOnly '-DFHC_WITH_RTSOPTS="-N2 -A2m"' main.c
 */
#include "Rts.h"

#ifndef FHC_RTSOPTS
#define FHC_RTSOPTS RtsOptsAll
#endif

extern StgClosure ZCMain_main_closure;

int main(int argc, char *argv[]) {
    RtsConfig conf = defaultRtsConfig;
    conf.rts_opts_enabled = FHC_RTSOPTS;
    conf.rts_opts_suggestions = true;
    conf.rts_hs_main = true;
#ifdef FHC_WITH_RTSOPTS
    conf.rts_opts = FHC_WITH_RTSOPTS;
#endif
    /* The garbage collector learns from a function's SRT which CAFs it still needs, and fhc emits
     * no SRTs. So every process that runs fhc's code must keep all CAFs. One whose own `main` GHC
     * compiled has to call `setKeepCAFs()` before it loads the code. */
    conf.keep_cafs = 1;
    return hs_main(argc, argv, &ZCMain_main_closure, conf);
}
