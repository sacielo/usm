! pf9: module-scope allocatable + do concurrent in subroutine (no dummy arg)
module data9
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  real(real32), allocatable :: g(:)
end module data9
program pf9
  use data9
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 200000
  integer :: i, bad
  real(real32) :: w
  integer :: ios

  allocate(g(n), stat=ios)
  if (ios /= 0) then; print *, "pf9 FAIL alloc"; stop 2; end if
  do i = 1, n; g(i) = real(i, real32); end do
  call kernel(n)
  bad = 0
  do i = 1, n
     w = real(i, real32) + 0.5_real32
     if (abs(g(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "pf9 ", merge("xx", "YY", bad==0), bad, "mism; g(1)=", g(1), "want 1.5"
  deallocate(g)
contains
  subroutine kernel(n)
    use data9
    implicit none
    integer, intent(in) :: n
    integer :: i
    do concurrent (i = 1:n)
       g(i) = g(i) + 0.5_real32
    end do
  end subroutine kernel
end program pf9
