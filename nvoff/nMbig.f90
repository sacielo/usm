! nM: cudaMallocManaged + a(n) explicit shape + OFF pragma (small correctness)
program nMbig
  use, intrinsic :: iso_c_binding
  use omp_lib
  implicit none
  !$omp requires unified_address
  interface
     function cuda_malloc_managed(p, size, flags) result(err) bind(C, name="cudaMallocManaged")
        import
        integer(c_int) :: err
        type(c_ptr), intent(out) :: p
        integer(c_size_t), value :: size
        integer(c_int), value :: flags
     end function
     function cuda_free(p) result(err) bind(C, name="cudaFree")
        import
        integer(c_int) :: err
        type(c_ptr), value :: p
     end function
  end interface
  integer, parameter :: n = 64000000
  type(c_ptr) :: p
  real(4), pointer :: a(:)
  integer :: i, bad, err, r
  real(8) :: t0, t1
  real(4) :: w
  err = cuda_malloc_managed(p, int(n*4, c_size_t), 0_c_int)
  if (err /= 0 .or. .not. c_associated(p)) then
     print *, "nM FAIL alloc err=", err
     stop 2
  end if
  call c_f_pointer(p, a, [n])
  do i = 1, n; a(i) = real(i, 4); end do
  call kernel(a, n)
  t0 = omp_get_wtime()
  do r = 1, 2000
     call kernel(a, n)
  end do
  t1 = omp_get_wtime()
  print "(a,f9.4,a)", "  2000 kernels in ", t1-t0, " s"
  bad = 0
  do i = 1, n
     w = real(i, 4) + 0.5_4
     if (abs(a(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "nMbig", bad, "mism; a(1)=", a(1), "want 1.5"
  err = cuda_free(p)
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
end program nMbig
