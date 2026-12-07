# usm

A minimal, **transparent GPU offload** scheme that works for existing C and Fortran
code without changing data clauses or adding per‑allocation bookkeeping.

## Files in this repository

| File | Language | Purpose |
|------|----------|---------|
| `usm.h` | C header | Redefines `malloc`, `calloc`, `realloc`, `free` to use Intel shared‑USM when the code is compiled with Intel `icx`/`ifx` and OpenMP enabled. When OpenMP is not active the macros are no‑ops, so the source compiles as normal C. |
| `usm.F90` | Fortran (fixed‑source) | Provides the same USM‑allocation behaviour for Fortran via the `usm_allocate` interface (see `usm.F90`). When compiled with Intel `ifx` + OpenMP, the allocation uses the `!$omp allocators` directive for zero‑copy USM; otherwise it falls back to plain `allocate`. |
| `usm_test.c` | C | Small end‑to‑end example using `usm.h`. It allocates an array, runs an offload loop with the `OFF` pragma, verifies the result and frees the memory. |
| `usm_test.F90` | Fortran | The Fortran counterpart of the C test. It uses the `usm.F90` allocation routine and a single `!$omp target teams distribute parallel do` region. |

## How to build

The compile commands are embedded at the top of each source file as a block that can be executed with `cat <file> | sh`.

### C test (`usm_test.c`)

```sh
# CPU‑only (any compiler supporting OpenMP)
# gcc -O2 -fopenmp usm_test.c -o usm_test_cpu

# Intel offload (ng2d – PVC)
# module load intel/2024.1.0
# icx -O3 -fiopenmp -fopenmp-targets=spir64 usm_test.c -o usm_test_intel

# NVIDIA offload (simba – GH200)
# module load cuda/13.1 nvidia/26.3
# nvc -O3 -mp=gpu -gpu=cc90 usm_test.c -o usm_test_nvidia
```

### Fortran test (`usm_test.F90`)

```sh
# CPU‑only
# gfortran -O2 usm.F90 usm_test.F90 -o usm_test_cpu

# Intel offload (PVC)
# module load intel/2024.1.0
# ifx -O3 -qopenmp -fopenmp-targets=spir64 usm.F90 usm_test.F90 -o usm_test_intel

# NVIDIA offload (GH200)
# module load cuda/13.1 nvidia/26.3
# nvfortran -O3 -mp=gpu -gpu=cc90 usm.F90 usm_test.F90 -o usm_test_nvidia
```

All four build variants produce a program that prints `OK` after a successful
verification of the offloaded computation. When OpenMP is disabled or the
compiler does not support offload, the same source builds and runs as a plain
CPU program.

## License

Public domain (CC0) – feel free to copy, modify, and reuse.
