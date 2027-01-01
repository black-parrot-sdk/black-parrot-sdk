// Toolchain smoke test: links functions from libperch itself, which hello.c
// doesn't use
#include "bp_utils.h"

int main(void) {
    bp_hprint(0xb);
    bp_finish(0);
    return 0;
}
