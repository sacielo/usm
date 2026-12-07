! nG: req=[!$omp requires unified_address] arg=a(*)
program nG
  use omp_lib
  implicit none
  !$omp requires unified_address

  integer, parameter :: n = 200000
  real(4), allocatable :: a(:)
  integer :: i, bad, ios
  real(4) :: w
  allocate(a(n), stat=ios)
  if (ios /= 0) then; print *, "nG FAIL alloc"; stop 2; end if
  do i = 1, n; a(i) = real(i, 4); end do
  call kernel(a, n)
  bad = 0
  do i = 1, n
     w = real(i, 4) + 0.5_4
     if (abs(a(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "nG", bad, "mism; a(1)=", a(1), "want 1.5"
  deallocate(a)
contains
  subroutine kernel(a, n)
    implicit none
    integer, intent(in) :: n
    real(4), intent(inout) :: a(n)
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       a(i) = a(i) + 0.5_4
    end do
  end subroutine kernel
end program nG
