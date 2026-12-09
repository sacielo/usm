# usm

A minimal, **transparent GPU offload** scheme for existing C and Fortran code:
one macro (`OFF`) marks a loop for offload, allocations become zero-copy USM
on Intel, and without OpenMP or without a device the same source runs as an
ordinary CPU program.

## Files

| File | Purpose |
|------|---------|
| `usm.h` | C header. Defines `OFF` as an offload pragma when OpenMP is active; on Intel it also redirects `malloc`/`calloc`/`realloc`/`free` to shared USM. No-ops otherwise. |
| `usm.F90` | Fortran module. Provides `usm_allocate(a, n, ios)`: USM allocation on Intel (`!$omp allocators`), plain `allocate` elsewhere. Compile it together with your code. |
| `usm_test.c` | C test: allocates, runs 4 `OFF` kernels, verifies. Array size from `argv[1]` (default 1e6). |
| `usm_test.F90` | Fortran test: same 4 kernels with flat `OFF` loops. Standalone: compiles without `usm.h`/`usm.F90`. |

Both test files are standalone: each defines `OFF` itself if not already
defined (offload pragma with OpenMP, inert otherwise).

## Build

Compile lines are embedded in the headers of each source file and can be run
with `cat <file> | sh`.

```sh
# C (usm_test.c)
gcc    -O2 -include usm.h usm_test.c -o usm_c_cpu
gcc    -O2 -include usm.h usm_test.c -o usm_c_omp    -fopenmp
icx    -O3 -include usm.h usm_test.c -o usm_c_intel  -fiopenmp -fopenmp-targets=spir64
nvc    -O3 -include usm.h usm_test.c -o usm_c_nvidia -mp=gpu -gpu=cc90

# Fortran (usm_test.F90)
gfortran  -O2 -cpp usm_test.F90 -o usm_f_cpu
gfortran  -O2 -cpp usm_test.F90 -o usm_f_omp   -fopenmp
ifx       -O3 -cpp usm_test.F90 -o usm_f_intel  -qopenmp -fopenmp-targets=spir64
nvfortran -O3 -cpp usm_test.F90 -o usm_f_nvidia -mp=gpu -gpu=cc90
```

`-cpp` is required for Fortran (it enables `#` directives in the file).

## Run

Every build prints `OK` after verifying all values. With a GPU present the
kernels run there; without OpenMP or without a device they run on the CPU
(parallel with `-fopenmp` builds and `OMP_NUM_THREADS`).

## License

Public domain (CC0) – feel free to copy, modify, and reuse.
