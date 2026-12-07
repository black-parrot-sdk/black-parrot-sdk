// Toolchain smoke test: compiled and linked against newlib + libperch (bare
// metal) and glibc (Linux)
#include <stdio.h>

int main(void) {
    printf("hello\n");
    return 0;
}
