! Compile options (run with: cat usm_test.F90 | sh)
! # gfortran -O2 -cpp -include usm.F90 usm_test.F90 -o usm_test_cpu
! # ifx -O3 -qopenmp -fopenmp-targets=spir64 -cpp -include usm.F90 usm_test.F90 -o usm_test_intel
! # nvfortran -O3 -mp=gpu -gpu=cc90 -cpp -include usm.F90 usm_test.F90 -o usm_test_nvidia

program usm_test

  use, intrinsic :: iso_fortran_env, only: real32, i8 => int64
  implicit none
  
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

  ! K1
  OFF
  do i = 1, n
    a(i) = a(i) + 0.5_real32
  end do

  ! K2
  OFF
  do i = 1, n
    a(i) = 0.5_real32 * a(i) * a(i)
  end do

  ! K3
  OFF
  do i = 1, n
    a(i) = a(i) + 1.0_real32
  end do

  ! K4
  OFF
  do i = 1, n
    a(i) = a(i) / 2.0_real32
  end do

  ! verification of all values
  do i = 1, n
    a0 = real(i-1, real32)   ! original values were i-1 before any kernels
    expected = 0.25_real32 * (a0 + 0.5_real32) * (a0 + 0.5_real32) + 0.5_real32
    if (abs(a(i) - expected) > 1.0e-3_real32 + 1.0e-5_real32 * abs(expected)) then
      write(*,*) 'MISMATCH at ', i, ': got ', a(i), ', expected ', expected
      stop 1
    end if
  end do
  write(*,*) 'OK'

  deallocate(a)
end program usm_test
