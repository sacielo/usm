! Compile commands (execute with: cat usm_alloc_intel.f90 | sh)
! # ifx -O3 -qopenmp -fopenmp-targets=spir64 usm_alloc_intel.f90 -o usm_alloc_intel
! usm_alloc_intel.f90 - shared-USM allocation for the OFF scheme (Intel build).
!
! Same module name and interface as usm_alloc.f90, so program sources do not
! change between vendors. Build ONLY with ifx + OpenMP:
!
!   ifx -O3 -qopenmp -fopenmp-targets=spir64 usm_alloc_intel.f90 prog.f90 -o prog
!
! The ALLOCATORS directive makes every allocate() shared USM: host- and
! device-accessible, so target regions take raw addresses with zero copies
! (verified on PVC: 48 bytes moved for whole-array kernels). Requires the
! dummy-arg convention (explicit-shape a(n) in offloaded routines) - see
! RESULTS.md. The directive must stay on the line immediately before the
! allocate statement.
!
! One call at each allocation site replaces plain allocate:
!
!   use usm_alloc
!   real(real32), allocatable :: a(:)
!   call usm_allocate(a, n)        ! instead of allocate(a(n))
!   ...
!   deallocate(a)               ! plain deallocate, as usual
!
! Note: unlike the portable file, this one needs `use omp_lib`: when OpenMP
! is active the ALLOCATORS directive resolves omp_target_shared_mem_alloc as
! an entity of that module (gfortran/ifx both reject the directive without
! the use).

module usm_alloc
   use, intrinsic :: iso_fortran_env, only: real32, real64
   use omp_lib
   implicit none
   private
   public :: usm_allocate

   interface usm_allocate
      module procedure usm_allocate_r32
      module procedure usm_allocate_r64
   end interface

contains

   subroutine usm_allocate_r32(a, n, ios)
      real(real32), allocatable, intent(inout) :: a(:)
      integer, intent(in) :: n
      integer, intent(out), optional :: ios
      if (allocated(a)) then
         deallocate(a)
      end if
      !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
      allocate(a(n), stat=ios)
   end subroutine usm_allocate_r32

   subroutine usm_allocate_r64(a, n, ios)
      real(real64), allocatable, intent(inout) :: a(:)
      integer, intent(in) :: n
      integer, intent(out), optional :: ios
      if (allocated(a)) then
         deallocate(a)
      end if
      !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
      allocate(a(n), stat=ios)
   end subroutine usm_allocate_r64

end module usm_alloc
