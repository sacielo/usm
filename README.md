# usm

Transparent GPU offload for existing C and Fortran code: a fixed, tiny
pragma set, no data clauses, no per-array bookkeeping beyond the
allocation call, and the same source compiles and runs as plain CPU code
when OpenMP is off. Verified on **Intel PVC** (ifx 2026.1.0) and
**NVIDIA GH200** (nvfortran 26.3 / CUDA 13.1). Full findings and the
why-behind-everything: [RESULTS.md](RESULTS.md).

## C

```c
#include <stdio.h>
#include <stdlib.h>
#include "usm.h"          /* after all system headers */

float *a = malloc(n * sizeof *a);
OFF for (int i = 0; i < n; i++) a[i] += 1;
free(a);
```

`OFF` = `omp target teams distribute parallel for`; malloc/free are
redirected to shared-USM only under `icx -fiopenmp`. Anything else builds
silently as plain C.

```sh
./build.sh c-intel     # icx -O3 -fiopenmp -fopenmp-targets=spir64 test.c
```

## Fortran

Three things in the source, then done:

```fortran
use usm_alloc
!$omp requires unified_address            ! one optional line per program
...
real(real32), allocatable :: a(:)
call usm_allocate(a, n)                   ! instead of allocate(a(n))
...
deallocate(a)                             ! as usual
```

**Hot loops** (in any subroutine, no data clauses):

```fortran
subroutine step(a, n)
  integer, intent(in) :: n
  real(real32), intent(inout) :: a(n)     ! explicit shape - see below
  integer :: i
  !$omp target teams distribute parallel do
  do i = 1, n
     a(i) = a(i) + 0.5_real32
  end do
end subroutine step
```

**The one convention that matters:** pass arrays to offloaded routines with
an explicit-shape dummy `a(n)`.

| dummy | Intel PVC | NVIDIA GH200 |
|---|---|---|
| `a(:)` | copies (host) / **silent data loss** (USM) | copies |
| `a(*)` | zero-copy (USM) / silent loss (host) | **silently updates 1 element** |
| `a(n)` | **zero-copy** (USM) | **correct** (copies over C2C) |

`a(n)` is the only cell that is correct on both vendors.

```sh
./build.sh intel     # ifx + usm_alloc_intel.f90  -> shared USM, zero copy
./build.sh nvidia    # nvfortran + usm_alloc.f90  -> host mem, C2C copies
./build.sh cpu       # gfortran, no OpenMP        -> plain Fortran
./test_off           # prints OK: all 1000000 values correct
```

## Layout

| file | role |
|---|---|
| `usm.h` / `usm.c` / `test.c` | C scheme (malloc interposition + OFF) |
| `usm_alloc.f90` | Fortran allocator, portable (nvfortran / gfortran / no-OpenMP) |
| `usm_alloc_intel.f90` | Fortran allocator, Intel build (shared USM) |
| `test_off.f90` | end-to-end Fortran test, one source for all three builds |
| `build.sh` | builds: `c-intel` / `intel` / `nvidia` / `cpu` |
| `f90off/`, `nvoff/` | probe archives (fA–gK on PVC, nA–nM on GH200) |
| `usm.f90`, `test_usm_cptr.f90` | the original `do concurrent` attempts (the bug that started this) |
