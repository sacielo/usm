! Compile options (run with: cat usm.F90 | sh)
! # gfortran -O2 usm.F90 usm_test.F90 -o usm_test_cpu
! # ifx -O3 -qopenmp -fopenmp-targets=spir64 usm.F90 usm_test.F90 -o usm_test_intel
! # nvfortran -O3 -mp=gpu -gpu=cc90 usm.F90 usm_test.F90 -o usm_test_nvidia

module usm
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

! End of usm module – the test program is in usm_test.F90
  use, intrinsic :: iso_fortran_env, only: real32, i8 => int64
  !$ use omp_lib                  ! compiled only when OpenMP is enabled
  implicit none
  !$omp requires unified_address

  integer(i8) :: n, i
  integer :: ios
  character(len=32) :: arg
  real(real32), allocatable :: a(:)
  real(real32) :: a0, expected

  n = 1000000_i8
  if (command_argument_count() >= 1) then
     call get_command_argument(1, arg)
     read(arg, *, iostat=ios) n
     if (ios /= 0 .or. n <= 0) then
        write(*,'(a)') 'usage: test_usm [n > 0]'
        stop 1
     end if
  end if
  write(*,'(a,i0,a,f0.1,a)') 'n = ', n, ' (', real(n, real32)*4.0/1048576.0, ' MiB)'

  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
  allocate(a(n), stat=ios)
  if (ios /= 0) then
     write(*,'(a)') 'alloc failed'
     stop 1
  end if
  write(*,'(a)') 'alloc success'

  do i = 1, n
     a(i) = real(i, real32)
  end do
  write(*,'(a)') 'Initialized on host success'

  ! K1
  do concurrent (i = 1:n)
     a(i) = a(i) + 0.5_real32
  end do
  ! K2
  do concurrent (i = 1:n)
     a(i) = 0.5_real32 * a(i) * a(i)
  end do
  ! K3
  do concurrent (i = 1:n)
     a(i) = a(i) + 1.0_real32
  end do
  ! K4
  do concurrent (i = 1:n)
     a(i) = a(i) / 2.0_real32
  end do

  ! Verify: 0.25*(a0+0.5)^2 + 0.5
  do i = 1, n
     a0 = real(i, real32)
     expected = 0.25_real32 * (a0 + 0.5_real32) * (a0 + 0.5_real32) + 0.5_real32
     if (abs(a(i) - expected) > 1.0e-3_real32 + 1.0e-5_real32 * abs(expected)) then
        write(*,'(a,i0,a,es14.6,a,es14.6)') 'MISMATCH at ', i, ': got ', a(i), ', expected ', expected
        stop 1
     end if
  end do
  write(*,'(a,i0,a)') 'OK: all ', n, ' values correct'

  deallocate(a)
end program test_usm
