! pf13: module allocatable + declare target link(g) + allocators clause + do concurrent, no dummy args
module d13
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  real(real32), allocatable :: g(:)
  !$omp declare target link(g)
end module d13

program pf13
  use, intrinsic :: iso_fortran_env, only: real32
  use omp_lib
  use d13
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 200000
  integer :: i, bad, ios
  real(real32) :: w
  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): g)
  allocate(g(n), stat=ios)
  if (ios /= 0) then; print *, "pf13 FAIL alloc"; stop 2; end if
  do i = 1, n; g(i) = real(i, real32); end do
  call kernel(n)
  bad = 0
  do i = 1, n
     w = real(i, real32) + 0.5_real32
     if (abs(g(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "pf13", bad, "mism; g(1)=", g(1), "want 1.5"
  deallocate(g)
contains
  subroutine kernel(n)
    use d13
    implicit none
    integer, intent(in) :: n
    integer :: i
    !$omp declare target
    do concurrent (i = 1:n)
       g(i) = g(i) + 0.5_real32
    end do
  end subroutine kernel
end program pf13
