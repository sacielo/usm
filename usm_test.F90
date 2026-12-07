! Compile options (run with: cat usm_test.F90 | sh)
! # gfortran -O2 usm.F90 usm_test.F90 -o usm_test_cpu
! # ifx -O3 -qopenmp -fopenmp-targets=spir64 usm.F90 usm_test.F90 -o usm_test_intel
! # nvfortran -O3 -mp=gpu -gpu=cc90 usm.F90 usm_test.F90 -o usm_test_nvidia

program usm_test
  use usm
  use, intrinsic :: iso_fortran_env, only: real32, i8 => int64
  implicit none
  !$omp requires unified_address
  integer(i8) :: n, i
  integer :: ios
  real(real32), allocatable :: a(:)
  real(real32) :: a0, expected

  n = 1000000_i8
  call usm_allocate(a, n, ios)
  if (ios /= 0) stop "alloc failed"

  do i = 1, n
    a(i) = real(i, real32)
  end do

  !$omp target teams distribute parallel do
  do i = 1, n
    a(i) = a(i) + 0.5_real32
  end do

  ! verify a few values
  a0 = real(12345, real32)
  expected = a0 + 0.5_real32
  if (abs(a(12345) - expected) > 1e-5_real32) then
    write(*,*) 'verification failed'
    stop 1
  end if
  write(*,*) 'OK'

  deallocate(a)
end program usm_test
