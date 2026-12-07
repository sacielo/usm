! Compile options (run with: cat usm.F90 | sh)
! # gfortran -O2 usm.F90 usm_test.F90 -o usm_test_cpu
! # ifx -O3 -qopenmp -fopenmp-targets=spir64 usm.F90 usm_test.F90 -o usm_test_intel
! # nvfortran -O3 -mp=gpu -gpu=cc90 usm.F90 usm_test.F90 -o usm_test_nvidia

#define OFF !$omp target teams distribute parallel do

module usm
!$omp requires unified_address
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
    real(real32), intent(inout), allocatable :: a(:)
    integer, intent(in) :: n
    integer, intent(out), optional :: ios
    if (allocated(a)) deallocate(a)
    !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
    allocate(a(n), stat=ios)
  end subroutine usm_allocate_r32

  subroutine usm_allocate_r64(a, n, ios)
    real(real64), intent(inout), allocatable :: a(:)
    integer, intent(in) :: n
    integer, intent(out), optional :: ios
    if (allocated(a)) deallocate(a)
    !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
    allocate(a(n), stat=ios)
  end subroutine usm_allocate_r64

end module usm
