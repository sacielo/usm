#include <stdio.h>
#include "usm.h"

int main(void) {
    const int n = 1000000;
    float *a = (float*)malloc(n * sizeof *a);
    if (!a) { perror("malloc"); return 1; }
    for (int i = 0; i < n; ++i) a[i] = (float)i;

    /* OFF is the macro that expands to the OpenMP offload pragma */
    OFF for (int i = 0; i < n; ++i) a[i] = a[i] + 0.5f;

    /* simple verification */
    if (fabsf(a[12345] - (12345.0f + 0.5f)) > 1e-5f) {
        fprintf(stderr, "verification failed\n");
        return 1;
    }
    printf("OK\n");
    free(a);
    return 0;
}

#if 0
# Compile options (run with: cat usm_test.c | sh)
# gcc -O2 -fopenmp -include usm.h usm_test.c -o usm_test_cpu
# On Intel offload (ng2d):
#   module load intel/2024.1.0
#   icx -O3 -fiopenmp -fopenmp-targets=spir64 usm_test.c -o usm_test_intel
# On NVIDIA (simba):
#   module load cuda/13.1 nvidia/26.3
#   nvc -O3 -mp=gpu -gpu=cc90 usm_test.c -o usm_test_nvidia
#endif
