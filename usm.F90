#if 0
  compile together with codes that use call usm_allocate(a, n, ios):
  gfortran  -O2 -cpp -D OFF= usm.F90 code.F90
  ifx       -O3 -cpp -D OFF= -include usm.F90 code.F90 -qopenmp -fopenmp-targets=spir64
  nvfortran -O3 -cpp -D OFF= -include usm.F90 code.F90 -mp=gpu -gpu=cc90
#endif

module usm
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
