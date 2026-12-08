#if 0
  gfortran -O2 -cpp usm.F90 usm_test.F90 -o usm_test_cpu
  gfortran -O2 -fopenmp -cpp usm.F90 usm_test.F90 -o usm_test_omp
  ifx -O3 -qopenmp -fopenmp-targets=spir64 -cpp usm.F90 usm_test.F90 -o usm_test_intel
  nvfortran -O3 -mp=gpu -gpu=cc90 -cpp usm.F90 usm_test.F90 -o usm_test_nvidia
#endif
#ifndef OFF
#define OFF !$omp target teams distribute parallel do
#endif

program usm_test
  use usm
  use, intrinsic :: iso_fortran_env, only: real32, i8 => int64
  implicit none
#if !defined(__PGI)
  !$omp requires unified_address
#endif

  integer(i8) :: n
  integer :: ni, i, ios
  real(real32), allocatable :: a(:)
  real(real32) :: a0, expected

  n = 1000000_i8
  ni = int(n)
  call usm_allocate(a, ni, ios)
  if (ios /= 0) then
    write(*,*) 'alloc failed'
    stop 1
  end if

  do i = 1, n; a(i) = real(i, real32); end do

  call k1(a, ni)
  call k2(a, ni)
  call k3(a, ni)
  call k4(a, ni)

  do i = 1, n
    a0 = real(i, real32)
    expected = 0.25_real32 * (a0 + 0.5_real32) * (a0 + 0.5_real32) + 0.5_real32
    if (abs(a(i) - expected) > 1.0e-3_real32 + 1.0e-5_real32 * abs(expected)) then
      write(*,*) 'MISMATCH at ', i, ': got ', a(i), ', expected ', expected
      stop 1
    end if
  end do
  write(*,*) 'OK'

  deallocate(a)

contains

  subroutine k1(a, n)
    implicit none
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(n)
    integer :: i
    OFF
    do i = 1, n; a(i) = a(i) + 0.5_real32; end do
  end subroutine k1

  subroutine k2(a, n)
    implicit none
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(n)
    integer :: i
    OFF
    do i = 1, n; a(i) = 0.5_real32 * a(i) * a(i); end do
  end subroutine k2

  subroutine k3(a, n)
    implicit none
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(n)
    integer :: i
    OFF
    do i = 1, n; a(i) = a(i) + 1.0_real32; end do
  end subroutine k3

  subroutine k4(a, n)
    implicit none
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(n)
    integer :: i
    OFF
    do i = 1, n; a(i) = a(i) / 2.0_real32; end do
  end subroutine k4

end program usm_test
