! Compile commands (execute with: cat test_off.f90 | sh)
! # gfortran -O2 usm_alloc.f90 test_off.f90 -o test_off_cpu
! # ifx -O3 -qopenmp -fopenmp-targets=spir64 usm_alloc_intel.f90 test_off.f90 -o test_off_intel
! # nvfortran -O3 -mp=gpu -gpu=cc90 usm_alloc.f90 test_off.f90 -o test_off_nvidia
! test_off.f90 - end-to-end test of the Fortran OFF scheme (Fortran mirror of
! Compile commands are provided in the separate script `compile.sh`.
! Fortran source cannot contain directly executable shell lines without using a preprocessor.
! Use `cat compile.sh | sh` to build the various targets.
!
! test.c). Four kernels in subroutines, each one a plain
!   !$omp target teams distribute parallel do
! on an explicit-shape a(n) dummy, array from usm_allocate. No data clauses, no
! map lists, no iso_c_binding - the same source builds and runs on:
!
!   ifx -O3 -qopenmp -fopenmp-targets=spir64 usm_allocate.f90 test_off.f90 -o test_off
!       (Intel PVC: shared USM, zero-copy; verify with OMP_TARGET_OFFLOAD=MANDATORY)
!   nvfortran -O3 -mp=gpu -gpu=cc90 usm_allocate.f90 test_off.f90 -o test_off
!       (NVIDIA GH200: host memory, copies over C2C)
!   gfortran -O2 usm_allocate.f90 test_off.f90 -o test_off
!       (any CPU-only build: silently inert, plain Fortran)
!
! The a(n) explicit-shape dummy is the convention, not a detail:
!   a(:) assumed shape  -> 72-byte descriptor; on Intel this forces full-array
!                           copies (host memory) or silently loses the data
!                           (USM). On NVHPC it works but copies.
!   a(*) assumed size   -> raw pointer with no extent; on NVHPC the runtime
!                           maps exactly one element (one value updated, the
!                           rest wrong); on Intel + USM it is zero-copy.
!   a(n) explicit shape -> raw pointer with extent; works on every tested
!                           toolchain. Use it in offloaded routines.
program test_off
   use usm_alloc
   use, intrinsic :: iso_fortran_env, only: real32, i8 => int64
   implicit none
   !$omp requires unified_address

   integer(i8) :: n, i
   integer :: ni
   integer :: ios
   character(len=32) :: arg
   real(real32), allocatable :: a(:)
   real(real32) :: a0, expected

   n = 1000000_i8
   if (command_argument_count() >= 1) then
      call get_command_argument(1, arg)
      read(arg, *, iostat=ios) n
      if (ios /= 0 .or. n <= 0) then
         write(*,'(a)') 'usage: test_off [n > 0]'
         stop 1
      end if
   end if
   write(*,'(a,i0,a)') 'n = ', n

   ni = int(n)
   call usm_allocate(a, ni, ios)
   if (ios /= 0) then
      write(*,'(a)') 'alloc failed'
      stop 1
   end if

   do i = 1, n
      a(i) = real(i, real32)
   end do

   call k1(a, ni)
   call k2(a, ni)
   call k3(a, ni)
   call k4(a, ni)

   ! verify: 0.25*(a0+0.5)^2 + 0.5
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

contains

   subroutine k1(a, n)
      implicit none
      integer, intent(in) :: n
      real(real32), intent(inout) :: a(n)
      integer :: i
      !$omp target teams distribute parallel do
      do i = 1, n
         a(i) = a(i) + 0.5_real32
      end do
   end subroutine k1

   subroutine k2(a, n)
      implicit none
      integer, intent(in) :: n
      real(real32), intent(inout) :: a(n)
      integer :: i
      !$omp target teams distribute parallel do
      do i = 1, n
         a(i) = 0.5_real32 * a(i) * a(i)
      end do
   end subroutine k2

   subroutine k3(a, n)
      implicit none
      integer, intent(in) :: n
      real(real32), intent(inout) :: a(n)
      integer :: i
      !$omp target teams distribute parallel do
      do i = 1, n
         a(i) = a(i) + 1.0_real32
      end do
   end subroutine k3

   subroutine k4(a, n)
      implicit none
      integer, intent(in) :: n
      real(real32), intent(inout) :: a(n)
      integer :: i
      !$omp target teams distribute parallel do
      do i = 1, n
         a(i) = a(i) / 2.0_real32
      end do
   end subroutine k4

end program test_off
