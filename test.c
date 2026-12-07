/*
icx -fiopenmp -fopenmp-targets=spir64 test.c -o test
*/
#include <stdio.h>
#if 0
# Compile commands (run with: cat test.c | sh)
# gcc -O2 -fopenmp test.c -o test_c_cpu
# On ng2d (Intel offload):
#   module load intel/2024.1.0
#   icx -O3 -fiopenmp -fopenmp-targets=spir64 test.c -o test_c
#endif
#include <math.h>
#include <omp.h>

#define N 1000000
#define OFF _Pragma("omp target teams distribute parallel for")
#pragma omp requires unified_address

int main(void) {
    int ndev = omp_get_num_devices(), dev = omp_get_default_device();
    printf("Non-host devices: %d, default device: %d\n", ndev, dev);

    float *a = omp_target_alloc_shared(N*sizeof(float), dev);
    if (!a) { fprintf(stderr, "alloc failed\n"); return 1; }
    printf("alloc_shared success\n");

    for (int i = 0; i < N; i++) a[i] = (float)(i + 1);
    printf("Initialized on host success\n");

    /*K1*/ OFF for(int i=0;i<N;i++) a[i]+= 0.5f;
    /*K2*/ OFF for(int i=0;i<N;i++) a[i] = 0.5f * a[i] * a[i];
    /*K3*/ OFF for(int i=0;i<N;i++) a[i]+= 1.0f;
    /*K4*/ OFF for(int i=0;i<N;i++) a[i] = a[i] / 2.0f;

    for (int i=0; i < N; i++) {
       float a0 = (float)(i + 1);  /* Verify: 0.25*(a0+0.5)^2 + 0.5 */
       float expected = 0.25f * (a0 + 0.5f) * (a0 + 0.5f) + 0.5f;
       if (fabsf(a[i] - expected) > 1e-3f) {
         printf("MISMATCH at %d: got %f, expected %f\n", i, a[i], expected);
         return 1;
       }
    }
    printf("OK: all %d values correct\n", N);

    omp_target_free(a, dev);
    return 0;
}
