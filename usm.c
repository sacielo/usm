/*
 icx usm.c -o usm      -fiopenmp -fopenmp-targets=spir64 #offload
 gcc usm.c -o usm_host -O2 -lm                           #plain C
*/
#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include "usm.h"   /* keep after the system headers */

int main(int argc, char **argv) {
    long n = (argc > 1) ? strtof(argv[1], NULL) : 1000000L;
    if (n <= 0) { fprintf(stderr, "usage: %s [n > 0]\n", argv[0]); return 1; }
    printf("n = %ld (%.1f MiB)\n", n, n * sizeof(float) / 1048576.0);

    float *a = malloc(n * sizeof(float));
    if (!a) { fprintf(stderr, "alloc failed\n"); return 1; }
    printf("alloc success\n");

    for (int i = 0; i < n; i++) a[i] = (float)(i + 1);
    printf("Initialized on host success\n");

    /*K1*/ OFF for(int i=0;i<n;i++) a[i]+= 0.5f;
    /*K2*/ OFF for(int i=0;i<n;i++) a[i] = 0.5f * a[i] * a[i];
    /*K3*/ OFF for(int i=0;i<n;i++) a[i]+= 1.0f;
    /*K4*/ OFF for(int i=0;i<n;i++) a[i] = a[i] / 2.0f;

    for (long i=0; i < n; i++) {
       float a0 = (float)(i + 1);  /* Verify: 0.25*(a0+0.5)^2 + 0.5 */
       float expected = 0.25f * (a0 + 0.5f) * (a0 + 0.5f) + 0.5f;
       if (fabsf(a[i] - expected) > 1e-3f) {
         printf("MISMATCH at %ld: got %f, expected %f\n", i, a[i], expected);
         return 1;
       }
    }
    printf("OK: all %ld values correct\n", n);

    free(a);
    return 0;
}
