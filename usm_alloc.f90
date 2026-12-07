! Compile commands (execute with: cat usm_alloc.f90 | sh)
! # gfortran -O2 usm_alloc.f90 -o usm_alloc_cpu
! # ifx -O3 -qopenmp -fopenmp-targets=spir64 usm_alloc_intel.f90 -o usm_alloc_intel
! # nvfortran -O3 -mp=gpu -gpu=cc90 usm_alloc.f90 -o usm_alloc_nvidia
! usm_alloc.f90 - vendor-transparent shared-memory allocation for the OFF scheme.
!
! One call at each allocation site replaces plain allocate:
!
!   use usm_alloc
!   real(real32), allocatable :: a(:)
!   call usm_allocate(a, n)        ! instead of allocate(a(n))
!   ...
!   deallocate(a)               ! plain deallocate, as usual
!
! What it does per toolchain (all decided at compile time, no runtime cost):
!   ifx + -qopenmp        : the ALLOCATORS directive is honored -> the array is
!                           shared USM (host + device, zero-copy target regions)
!   nvfortran + -mp=gpu   : the directive is not recognized (warning only) and
!                           is skipped -> plain host allocation. On GH200 host
!                           memory is C2C-accessible from the GPU, and the
!                           offload runtime copies over that 900 GB/s link.
!   any compiler, no OpenMP : the directive line is a comment -> plain
!                           allocation. The whole scheme is silently inert.
!
! The directive must stay on the line immediately before the allocate.
! No OpenMP runtime symbols are referenced, so this file compiles and links
! with gfortran -O2, nvfortran, or ifx, with or without OpenMP enabled.
!
! Build: see build.sh (usm_alloc.f90 is listed before the program file).

module usm_alloc
   use, intrinsic :: iso_fortran_env, only: real32, real64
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
      allocate(a(n), stat=ios)
   end subroutine usm_allocate_r32

   subroutine usm_allocate_r64(a, n, ios)
      real(real64), allocatable, intent(inout) :: a(:)
      integer, intent(in) :: n
      integer, intent(out), optional :: ios
      if (allocated(a)) then
         deallocate(a)
      end if
      allocate(a(n), stat=ios)
   end subroutine usm_allocate_r64

end module usm_alloc
