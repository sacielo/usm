! gB: alloc=ptr arg="real(real32), intent(inout) :: a(n)" loop=OFF pragma
program gB
  use, intrinsic :: iso_fortran_env, only: real32
  use, intrinsic :: iso_c_binding
  use omp_lib
  implicit none
  !$omp requires unified_address
  interface
     function myalloc(nb, d) bind(C, name="omp_target_alloc_shared")
        import :: c_ptr, c_size_t, c_int
        type(c_ptr) :: myalloc
        integer(c_size_t), value :: nb
        integer(c_int), value :: d
     end function
     subroutine myfree(p, d) bind(C, name="omp_target_free")
        import :: c_ptr, c_int
        type(c_ptr), value :: p
        integer(c_int), value :: d
     end subroutine
  end interface
  integer, parameter :: n = 200000
  type(c_ptr) :: ptr
  real(real32), pointer :: a(:)
  integer :: i, bad, ios
  real(real32) :: w
  ptr = myalloc(n*4_c_size_t, int(omp_get_default_device(), c_int))
  if (.not. c_associated(ptr)) then; print *, "gB FAIL alloc"; stop 2; end if
  call c_f_pointer(ptr, a, [n])
  do i = 1, n; a(i) = real(i, real32); end do
  call kernel(a, n)
  bad = 0
  do i = 1, n
     w = real(i, real32) + 0.5_real32
     if (abs(a(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "gB", bad, "mism; a(1)=", a(1), "want 1.5"
  call myfree(ptr, int(omp_get_default_device(), c_int))
contains
  subroutine kernel(a, n)
    implicit none
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(n)
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       a(i) = a(i) + 0.5_real32
    end do
  end subroutine kernel
end program gB
