module kern_c
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
contains
  subroutine axpy(a, b, n, alpha)
    integer, intent(in) :: n
    real(real32), contiguous, intent(inout) :: a(*)
    real(real32), contiguous, intent(inout) :: b(*)
    real(real32), intent(in) :: alpha
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       b(i) = alpha*a(i) + b(i)
    end do
  end subroutine axpy
end module kern_c
