! npat: req=[!$omp requires unified_address] arg=a(*)
program npat
  use omp_lib
  implicit none
  !$omp requires unified_address

  integer, parameter :: n = 200000
  real(4), allocatable :: a(:)
  integer :: i, bad, ios
  real(4) :: w
  allocate(a(n), stat=ios)
  if (ios /= 0) then; print *, "npat FAIL alloc"; stop 2; end if
  do i = 1, n; a(i) = real(i, 4); end do
  call kernel(a, n)
  bad = 0
  do i = 1, n
     w = real(i, 4) + 0.5_4
     if (abs(a(i) - w) > 1.0e-3) bad = bad + 1
  end do
    print *, "npat", bad, "mism"
  print *, "  a(1..6)=", (a(i), i=1,6)
  print *, "  a(n-3..n)=", (a(i), i=n-3,n)
  print *, "  expected 1.5 2.5 3.5 ... last=", real(n,4)+0.5_4
  deallocate(a)
contains
  subroutine kernel(a, n)
    implicit none
    integer, intent(in) :: n
    real(4), intent(inout) :: a(*)
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       a(i) = a(i) + 0.5_4
    end do
  end subroutine kernel
end program npat
