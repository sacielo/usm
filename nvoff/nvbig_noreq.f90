! nvbig_noreq: 2000 kernels x 256MB, host allocate, a(n) explicit shape, no requires
program nvbig_noreq
  use omp_lib
  implicit none

  integer, parameter :: n = 64000000
  real(4), allocatable :: a(:)
  integer :: i, ios, r
  real(8) :: t0, t1
  allocate(a(n), stat=ios)
  if (ios /= 0) then; print *, "nvbig_noreq FAIL alloc"; stop 2; end if
  a = 1.0_4
  call kernel(a, n)
  t0 = omp_get_wtime()
  do r = 1, 2000
     call kernel(a, n)
  end do
  t1 = omp_get_wtime()
  print "(a,f9.4,a)", "  2000 kernels in ", t1-t0, " s"
  print *, "check a(1)=", a(1)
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
end program nvbig_noreq
