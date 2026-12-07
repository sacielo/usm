# Fortran GPU offload, transparent/non-intrusive scheme on Intel PVC (ifx 2026.1.0)

Probes run on ng2d. Build: `ifx -O3 -qopenmp -fopenmp-target-do-concurrent -fopenmp-targets=spir64`.
Run: `OMP_TARGET_OFFLOAD=MANDATORY`, accounting via `LIBOMPTARGET_INFO=63` counting
`Entering OpenMP kernel` (launches) and summing `Size=` (bytes moved).
Kernel is always `a(i) = a(i) + 0.5` over n=200000, verified on the host afterwards.

## The rule (root cause of the original `do concurrent` bug report)

Fortran passes an **assumed-shape** dummy `a(:)` as a 72-byte **descriptor**; an
**assumed-size** `a(*)` or explicit-shape `a(n)` dummy passes the **raw base address**,
exactly like a C `float *`. The OpenMP target runtime treats these completely differently:

| dummy arg shape | actual arg memory | runtime behaviour | result |
|---|---|---|---|
| `a(:)` descriptor | host `allocate` | copies payload every region (255x8MB observed for 51 kernels) | correct, slow |
| `a(:)` descriptor | shared USM | maps only the 72-byte descriptor, **skips the payload** | **silent data loss** |
| `a(*)` / `a(n)` raw addr | host `allocate` | no copy, device dereferences host VA | **silent data loss** |
| `a(*)` / `a(n)` raw addr | shared USM | no copy, device dereferences USM | **correct + zero copy** |

So the Fortran failure is not `do concurrent` vs OFF pragma — it is **descriptor × USM**, where
the runtime under-maps the pointee and launches a kernel that writes through a stale base
pointer. Same 120 bytes copied, exit code 0, host array pristine.

## Verified-good Fortran recipe (zero copy, no data clauses)

```fortran
! main program: one line, optional (gG works without it)
!$omp requires unified_address

! allocation: pure standard Fortran, no iso_c_binding needed (probe gC/gF)
!$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
allocate(a(n))

! hot loop, in any (sub)routine, array passed as RAW ADDRESS:
subroutine axpy(a, b, n, alpha)
  integer, intent(in) :: n
  real(real32), intent(inout) :: a(*)          ! NOT a(:)
  real(real32), intent(inout) :: b(*)
  real(real32), intent(in) :: alpha
  integer :: i
  !$omp target teams distribute parallel do    ! one fixed pragma, no data clauses
  do i = 1, n
     b(i) = alpha*a(i) + b(i)
  end do
end subroutine axpy
```

Passes: `gA` (USM+c_ptr, `a(*)`), `gB` (`a(n)`), `gC` (allocators clause, `a(*)`),
`gE` (`do concurrent`), `gF` (`a(n)` + allocators), `gG` (no `requires`),
`gH` (**external module procedure**, 2 USM arrays + scalar), `gI` (offset slice `a(2:n-1)`,
100 repeated kernels, 48 bytes total).

`do concurrent` and the explicit OFF pragma are **equivalent** once the dummy is `a(*)`.

## Measured payoff (perf.f90, n=2e6 / 8 MB, 50 kernels, same pragma)

| route | total | per kernel | bytes moved |
|---|---|---|---|
| descriptor `a(:)` + host alloc | 0.0763 s | 1.5 ms | 255x8 MB ≈ 2 GB |
| `a(*)` + shared USM | 0.0009 s | ~18 us | **48 bytes total** |

~83x. Copy traffic, not compute, dominates the descriptor route.

## Graceful degradation (hard requirement, verified)

| build | result |
|---|---|
| `ifx -O2` no `-qopenmp` | builds, `0 mism` correct CPU code |
| `gfortran -O2` (no offload) | builds, `0 mism` correct CPU code |

`!$omp allocators` and the loop directive are comments without OpenMP; `allocate` stays plain.

## Traps found (all cost me a wrong conclusion at some point)

1. **`!$omp declare target` on a subroutine is a red herring.** It makes the routine
   device-callable but does NOT offload a host-side call: `pf3/pf12/pf13/pf14` reported
   "PASS" with **0 kernel launches** — they ran on the CPU the whole time. Always verify
   offload by counting `Entering OpenMP kernel`, never by result alone (a silently
   non-offloaded kernel produces the *correct* answer).
2. **Strided sections are silently wrong** with `a(*)`: `gJ` `a(1:n:2)` -> 100000 mism,
   b untouched. Contiguous slices (`a(2:n-1)`) are fine (`gI`). No compiler guardrail:
   `CONTIGUOUS` is rejected on assumed-size dummies (#8369), and `declare target(g)`
   list form needs TO/ENTER (#9087). Convention + unit test only.
3. **Module-scope globals can't be referenced from an offloaded routine**: #8695 demands
   the global itself be declare target. Pass arrays as arguments.
4. **`requires unified_shared_memory` is not supported** by this runtime:
   `Required "unified_shared_memory" is not supported`, device init fails. Use
   `unified_address` + explicit shared allocation (as the C side already does).
5. `LIBOMPTARGET_LEVEL_ZERO_USM_RESIDENT=0/1` makes no difference to any of this.
6. `pf2` (USM + descriptor `do concurrent`) passed on one compute node and failed on
   another — the broken descriptor path is node-flaky. Don't trust single runs.
7. Timing vars must be `real(8)`; single-precision `omp_get_wtime()` diffs print 0.000.

## Design implication

The C scheme (interpose `malloc` -> `omp_target_alloc_shared`) and this Fortran scheme are
the same idea: **make the memory device-accessible and let the compiler pass raw addresses.**
For Fortran the extra constraint is the dummy-arg *shape*, not the allocation API.
`a(:)` must be avoided in offloaded routines; `a(*)`/`a(n)` is already the shape used by
most legacy F77-derived code, so existing code is likely already compatible.
