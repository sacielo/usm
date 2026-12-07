! pf12: local allocatable + allocators clause (USM) + dummy arg + do concurrent + declare target
program pf12
  use, intrinsic :: iso_fortran_env, only: real32
  use omp_lib
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 200000
  real(real32), allocatable :: a(:)
  integer :: i, bad, ios
  real(real32) :: w
  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
  allocate(a(n), stat=ios)
  if (ios /= 0) then; print *, "pf12 FAIL alloc"; stop 2; end if
  do i = 1, n; a(i) = real(i, real32); end do
  call kernel(a, n)
  bad = 0
  do i = 1, n
     w = real(i, real32) + 0.5_real32
     if (abs(a(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "pf12", bad, "mism; a(1)=", a(1), "want 1.5"
  deallocate(a)
contains
  subroutine kernel(a, n)
    implicit none
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(:)
    integer :: i
    !$omp declare target
    do concurrent (i = 1:n)
       a(i) = a(i) + 0.5_real32
    end do
  end subroutine kernel
end program pf12
