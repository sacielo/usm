#if 0
  gfortran -O2 -cpp usm.F90 usm_test.F90 -o usm_test_cpu
  ifx -O3 -qopenmp -fopenmp-targets=spir64 -cpp usm.F90 usm_test.F90 -o usm_test_intel
  nvfortran -O3 -mp=gpu -gpu=cc90 -cpp usm.F90 usm_test.F90 -o usm_test_nvidia
#endif

module usm
#if !defined(__PGI)
!$omp requires unified_address
#endif
  use, intrinsic :: iso_fortran_env, only: real32, real64
#if defined(__INTEL_LLVM_COMPILER)
  !$ use omp_lib
#endif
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
#if defined(__INTEL_LLVM_COMPILER)
    !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
#endif
    allocate(a(n), stat=ios)
  end subroutine usm_allocate_r32

  subroutine usm_allocate_r64(a, n, ios)
    real(real64), allocatable, intent(inout) :: a(:)
    integer, intent(in) :: n
    integer, intent(out), optional :: ios
    if (allocated(a)) then
      deallocate(a)
    end if
#if defined(__INTEL_LLVM_COMPILER)
    !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
#endif
    allocate(a(n), stat=ios)
  end subroutine usm_allocate_r64

end module usm
