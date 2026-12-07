! fI: OFF-pragma in sub over MODULE array (no dummy args); HOST alloc, module array, requires unified_address
module dfI
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  real(real32), allocatable :: g(:)
end module dfI
program fI
  use dfI
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 200000
  integer :: i, bad, ios
  real(real32) :: w
  allocate(g(n), stat=ios)
  if (ios /= 0) then; print *, "fI FAIL alloc"; stop 2; end if
  do i = 1, n; g(i) = real(i, real32); end do
  call kernel(n)
  bad = 0
  do i = 1, n
     w = real(i, real32) + 0.5_real32
     if (abs(g(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "fI ", bad, "mism; g(1)=", g(1), "want 1.5"
  deallocate(g)
contains
  subroutine kernel(n)
    use dfI
    implicit none
    integer, intent(in) :: n
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       g(i) = g(i) + 0.5_real32
    end do
  end subroutine kernel
end program fI
