! fH: OFF-pragma in sub over MODULE array (no dummy args); HOST alloc, module array, requires unified_shared_memory
module dfH
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  real(real32), allocatable :: g(:)
end module dfH
program fH
  use dfH
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  !$omp requires unified_shared_memory
  integer, parameter :: n = 200000
  integer :: i, bad, ios
  real(real32) :: w
  allocate(g(n), stat=ios)
  if (ios /= 0) then; print *, "fH FAIL alloc"; stop 2; end if
  do i = 1, n; g(i) = real(i, real32); end do
  call kernel(n)
  bad = 0
  do i = 1, n
     w = real(i, real32) + 0.5_real32
     if (abs(g(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "fH ", bad, "mism; g(1)=", g(1), "want 1.5"
  deallocate(g)
contains
  subroutine kernel(n)
    use dfH
    implicit none
    integer, intent(in) :: n
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       g(i) = g(i) + 0.5_real32
    end do
  end subroutine kernel
end program fH
