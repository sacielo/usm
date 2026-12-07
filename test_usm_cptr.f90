! DIAGNOSTIC variant of test_usm.f90: same kernels, but the array is allocated
! by calling omp_target_alloc_shared through iso_c_binding (not standard
! Fortran, OpenMP runtime required). Purpose: find out whether the failure
! comes from the !$omp allocators line or from the do concurrent mapping.
!
!   ifx -O3 -qopenmp -fopenmp-target-do-concurrent -fopenmp-targets=spir64 test_usm_cptr.f90 -o test_usm_cptr
!   OMP_TARGET_OFFLOAD=MANDATORY LIBOMPTARGET_INFO=48 ./test_usm_cptr
program test_usm_cptr
  use, intrinsic :: iso_fortran_env, only: real32, i8 => int64
  use, intrinsic :: iso_c_binding
  use omp_lib
  implicit none
  !$omp requires unified_address

  interface
     function myomp_target_alloc_shared(nbytes, dev) bind(C, name="omp_target_alloc_shared")
        import :: c_ptr, c_size_t, c_int
        type(c_ptr) :: omp_target_alloc_shared
        integer(c_size_t), value :: nbytes
        integer(c_int), value :: dev
     end function
     subroutine myomp_target_free(p, dev) bind(C, name="omp_target_free")
        import :: c_ptr, c_int
        type(c_ptr), value :: p
        integer(c_int), value :: dev
     end subroutine
  end interface

  integer(i8) :: n, i
  integer :: ios
  character(len=32) :: arg
  real(real32), pointer :: a(:)
  type(c_ptr) :: p
  real(real32) :: a0, expected

  n = 1000000_i8
  if (command_argument_count() >= 1) then
     call get_command_argument(1, arg)
     read(arg, *, iostat=ios) n
     if (ios /= 0 .or. n <= 0) then
        write(*,'(a)') 'usage: test_usm_cptr [n > 0]'
        stop 1
     end if
  end if
  write(*,'(a,i0)') 'n = ', n

  p = omp_target_alloc_shared(int(n, c_size_t) * 4_c_size_t, int(omp_get_default_device(), c_int))
  if (.not. c_associated(p)) then
     write(*,'(a)') 'alloc failed'
     stop 1
  end if
  call c_f_pointer(p, a, [n])
  write(*,'(a)') 'alloc success'

  do i = 1, n
     a(i) = real(i, real32)
  end do
  write(*,'(a)') 'Initialized on host success'

  do concurrent (i = 1:n)
     a(i) = a(i) + 0.5_real32
  end do
  do concurrent (i = 1:n)
     a(i) = 0.5_real32 * a(i) * a(i)
  end do
  do concurrent (i = 1:n)
     a(i) = a(i) + 1.0_real32
  end do
  do concurrent (i = 1:n)
     a(i) = a(i) / 2.0_real32
  end do

  do i = 1, n
     a0 = real(i, real32)
     expected = 0.25_real32 * (a0 + 0.5_real32) * (a0 + 0.5_real32) + 0.5_real32
     if (abs(a(i) - expected) > 1.0e-3_real32 + 1.0e-5_real32 * abs(expected)) then
        write(*,'(a,i0,a,es14.6,a,es14.6)') 'MISMATCH at ', i, ': got ', a(i), ', expected ', expected
        stop 1
     end if
  end do
  write(*,'(a,i0,a)') 'OK: all ', n, ' values correct'

  call myomp_target_free(p, int(omp_get_default_device(), c_int))
end program test_usm_cptr
