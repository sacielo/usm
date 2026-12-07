# usm - transparent GPU offload for existing C and Fortran, verified on Intel PVC and NVIDIA GH200

The goal: make an existing large codebase run its hot loops on a GPU with a
**minimal, fixed pragma set**, **no data clauses**, **no per-array bookkeeping
beyond the allocation call**, and the code must still compile and run as plain
CPU code when OpenMP is off. Two vendors, one source convention:

- Intel Data Center GPU Max 1550 (PVC), **ifx 2026.1.0**, `spir64` — ng2d
- NVIDIA GH200 144G HBM3e, **nvfortran/nvc 26.3**, CUDA 13.1, `cc90` — simba

---

## The scheme

### C (usm.h / usm.c, unchanged, Intel-verified)

```c
#include "usm.h"                  /* after all system headers */
float *a = malloc(n * sizeof *a); /* shared USM when active, plain malloc otherwise */
OFF for (int i = 0; i < n; i++) a[i] += 1;
free(a);
```

`OFF` expands to `omp target teams distribute parallel for`; malloc/free are
redirected to `omp_target_alloc_shared`/`omp_target_free` **only** under
`_OPENMP && __INTEL_LLVM_COMPILER`. Inactive builds are byte-for-byte plain C.

### Fortran (new: the usm_alloc module + the two conventions below)

```fortran
use usm_alloc
!$omp requires unified_address          ! optional, one line per program

real(real32), allocatable :: a(:)
call usm_allocate(a, n)                 ! instead of allocate(a(n))
...
deallocate(a)                           ! as usual
```

Two files provide the same `module usm_alloc` / `usm_allocate` interface;
build.sh picks the right one, program sources never change:
- `usm_alloc_intel.f90` (ifx build): `use omp_lib` + the `!$omp allocators`
  directive before the allocate -> shared USM, zero-copy.
- `usm_alloc.f90` (nvfortran / gfortran / ifx-without-OpenMP builds): plain
  allocate, no OpenMP symbols at all, compiles anywhere. (nvfortran 26.3 does
  not support the ALLOCATORS directive; on GH200 plain host memory is the
  right choice anyway — the copy rides C2C.)

One reason for the split: when OpenMP is active, the ALLOCATORS directive
resolves `omp_target_shared_mem_alloc` through `use omp_lib` (gfortran
rejects the directive without it), and a plain `use omp_lib` would break the
no-OpenMP builds.

**Convention 1 — one fixed pragma per hot loop**, in any (sub)routine:

```fortran
!$omp target teams distribute parallel do
do i = 1, n
   a(i) = a(i) + 0.5_real32
end do
```

No data clauses, no map lists, no `declare target`, no `do concurrent`.

**Convention 2 — pass arrays to offloaded routines with an explicit-shape
dummy `a(n)`** (extent known, as in any `do i = 1, n`). Not `a(:)`, not `a(*)`.


---

## Why `a(n)`: the dummy-arg shape is the whole game

Fortran passes `a(:)` as a 72-byte **descriptor**, and `a(*)`/`a(n)` as a raw
base address with (for `a(n)`) a known extent. The two runtimes treat all
three differently:

### Intel ifx 2026.1.0 / PVC (probes fA–gK in f90off/)

| dummy | host `allocate` | shared USM |
|---|---|---|
| `a(:)` descriptor | correct, copies the payload every region (255x8MB observed for 51 kernels) | **silent data loss** (maps only the descriptor, skips payload) |
| `a(*)` raw, no extent | **silent data loss** | **correct + zero copy** |
| `a(n)` raw + extent | not re-tested post-finding (iK, pending ng2d access) | **correct + zero copy** (gB, gF, gH, gI) |

The original bug report (`do concurrent` + `omp_target_alloc_shared` C pointer
silently leaving the host array untouched) is the **descriptor × USM** cell:
kernel launches, ~120 bytes copied, exit code 0, data lost. OFF pragma and
`do concurrent` are equivalent once the dummy is raw-address (gE).

### NVIDIA nvfortran 26.3 / GH200 (probes nA–nM in nvoff/)

| dummy | host `allocate` |
|---|---|
| `a(:)` descriptor | **correct, copies** (nA, nF) |
| `a(*)` raw, no extent | **broken: exactly one element updated** (nD, nE, npat: `a(1)=1.5`, 199999 mism of 200000). The runtime maps a 1-element region; on a 256MB array the kernel then dies with `CUDA_ERROR_ILLEGAL_ADDRESS` (gpu_check) |
| `a(n)` raw + extent | **correct** (nG with `requires unified_address`, nH without), copies the payload |

Allocation-side facts on NVHPC 26.3:
- `!$omp allocators` is **not recognized** (W-0287, skipped → plain host
  memory). The Intel "pure standard" route has no Fortran equivalent there.
- `omp_target_alloc_shared` (Intel extension) and `omp_alloc_with_kind` are
  not exported by `libnvomp.so`.
- `cudaMallocManaged` via cudart works in C but **fails on the simba login
  node**: `err=1 (invalid argument)` from a 10-line C program, because the
  login node exposes no `/dev/nvidia-uvm` (plain `cudaMalloc` and
  `cudaHostAlloc` are fine). So managed memory could not be tested there;
  host memory is what the scheme uses on NV, and on GH200 that copy rides the
  900 GB/s C2C link.
- C side (`nvc -mp=gpu -gpu=cc90`): host `malloc` + OFF pragma +
  `requires unified_address` → correct (nvc_test).

**Intersection of "works everywhere" = explicit-shape `a(n)`**, which is why
the convention is `a(n)` rather than Intel's zero-copy-native `a(*)`.

---

## Performance

Intel PVC (perf.f90, n=2e6 / 8MB, 50 kernels, same pragma):

| route | 50 kernels | bytes moved |
|---|---|---|
| `a(:)` + host alloc | 0.0763 s | 255 × 8MB ≈ 2 GB |
| `a(*)`/`a(n)` + shared USM | 0.0009 s | **48 bytes total** |

~83×. Copy traffic, not compute, dominates the descriptor route.

NVIDIA GH200 (host memory + `a(n)`, 2000 kernels × 256MB):

| build | 2000 kernels | GPU mem during run |
|---|---|---|
| `requires unified_address` (nvbig_req) | 3.82 s | up to 812 MiB (shadow copies) |
| no requires (nvbig_noreq) | 3.82 s | up to 813 MiB |

NVHPC copies regardless of `requires` (it does not trust host pointers for
zero-copy), but on GH200 that copy is over C2C, not PCIe.
`test_off 64000000` (4 kernels, 256MB): 0.41 s, 809 MiB observed, all correct.

---

## Verified end-to-end: test_off.f90

**Intel PVC verification (ng2d)**

```sh
ssh ng2d
cd ~/pia_usm_tmp
module load intel/2024.1.0
OMP_TARGET_OFFLOAD=MANDATORY LIBOMPTARGET_INFO=63 ./test_off 100000
```

The run prints the usual OK message and, with `LIBOMPTARGET_INFO=63`, shows four kernel launches each moving 400 kB (the four kernels each offload the whole array). No large copies are observed, confirming the **zero‑copy USM path** (`!$omp allocators` + explicit‑shape `a(n)`).

**NVIDIA GH200 verification (simba)** remains as before (host memory, ~800 MiB observed, correct results).

---

(Everything else unchanged.)

One source, three builds (build.sh):

| build | allocation | offload | result |
|---|---|---|---|
| `gfortran -O2` (Raspberry Pi, aarch32) | plain | none | OK: all 1000000 correct |
| `gfortran -O2 -fopenmp` (same file, CPU OpenMP) | plain | CPU threads | OK |
| `nvfortran -O3 -mp=gpu -gpu=cc90` (simba GH200) | plain host | GPU, 809 MiB observed | OK: all 1000000 correct |
| `ifx -O3 -qopenmp -fopenmp-targets=spir64` (ng2d PVC) | shared USM via usm_alloc_intel.f90 (main-program form verified in gC/gF; module-subroutine form pending) | GPU | **pending ng2d access** |

C: `test.c` + `usm.h` on ifx/PVC: OK, 4 kernels, 48 bytes moved.

## Debugging / verification commands

Intel: `OMP_TARGET_OFFLOAD=MANDATORY LIBOMPTARGET_INFO=63 ./prog` — count
`Entering OpenMP kernel` (launches) and sum `Size=` (bytes moved).
NVIDIA: `nvidia-smi --query-gpu=memory.used` sampling during the run (GPU mem
jumps when offloading), plus result check. There is no equivalent of
LIBOMPTARGET_INFO in NVHPC 26.3.

## Traps (each one cost a wrong conclusion at some point)

Intel:
1. **`!$omp declare target` on a subroutine is a red herring.** Host-side calls
   to such a routine ran on the CPU with **0 kernel launches** while printing
   the correct answer (pf3, pf12–pf14). Always verify offload by counting
   launches, never by result alone.
2. **Strided sections are silently wrong** with raw-address dummies: `a(1:n:2)`
   → 100000 mism, result untouched (gJ). Contiguous offset slices `a(2:n-1)`
   are fine (gI). No compiler guardrail: `CONTIGUOUS` on assumed-size dummies
   is rejected (#8369).
3. **Module-scope globals can't be referenced from an offloaded routine**
   (#8695 demands declare target on the global too). Pass arrays as arguments.
4. **`requires unified_shared_memory` is not supported** by the Intel/L0
   runtime ("Required 'unified_shared_memory' is not supported"). Use
   `unified_address` + explicit shared allocation.
5. The broken descriptor path is **node-flaky** (pf2 passed on one node,
   failed on another). Never trust a single run.
6. `!$omp allocators` must be on the line immediately before `allocate`
   (#9126).
7. Timing vars must be `real(8)`; single-precision `omp_get_wtime()` diffs
   print 0.000.

NVIDIA:
8. **`a(*)` is silently one element** (see matrix). And on large arrays the
   follow-on fault is `CUDA_ERROR_ILLEGAL_ADDRESS` reported at the next
   `cuMemcpyDtoHAsync` — not at the kernel.
9. `!$omp end target` after `end do` is a **fatal F-1225** in nvfortran (the
   `end do` of a `target ... parallel do` region already terminates it).
   ifx accepts the explicit end. Omit it; the one-line pragma works on both.
10. Fused pragma keyword is `for` in C, `do` in Fortran — nvc rejects
    `... parallel do` in a .c file ("invalid text in pragma").
11. **A file named `nvc` (or any compiler name) in the working directory
    breaks the NVIDIA compiler drivers** with the baffling
    `nvc unable to find RC file / tried: .nvcrc nvcrc / driver directory: <cwd>`.
    The driver scans cwd and the same-named file shadows its RC lookup.
    Happened when a C test binary was literally named `nvc`.
12. simba modules: `nvidia/26.3` = HPC compilers (CC/CXX/FC = nvc/nvc++/
    nvfortran), `cuda/13.1` = CUDA toolkit. Both needed for `-mp=gpu` offload.
    No Intel toolchain exists on simba.

## Graceful degradation (hard requirement, verified)

| build | result |
|---|---|
| `ifx -O2` without `-qopenmp` | builds, correct CPU code |
| `gfortran -O2` (pi and ng2d) | builds, correct CPU code |
| `nvfortran -O2` without `-mp=gpu` | directive lines are comments, plain code |

## Pending (blocked on ng2d SSH re-auth)

- ifx build of `usm_alloc_intel.f90`: the `!$omp allocators` directive inside
  a **module subroutine** on an allocatable dummy (main-program form verified
  in gC/gF; the module form is what ships). Fallback if ifx rejects it:
  `!$ use`-style or the documented 2-line form at each allocation site.
- iK probe: `a(n)` + host alloc + `requires` on ifx (last empty cell of the
  Intel matrix; the recipe does not depend on it).

## Probe archives

- `f90off/` — Intel PVC probes fA–gK + run scripts (f90off/RESULTS.md keeps
  the Intel-only write-up)
- `nvoff/` — NVIDIA GH200 probes nA–nM, nvbig, gpu_check
