! pf14: module POINTER + declare target link(g) + USM via c_ptr + do concurrent, no dummy args
module d14
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
  real(real32), pointer :: g(:)
  !$omp declare target link(g)
end module d14

program pf14
  use, intrinsic :: iso_fortran_env, only: real32
  use, intrinsic :: iso_c_binding
  use omp_lib
  use d14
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
  integer :: i, bad, ios
  real(real32) :: w
  ptr = myalloc(n*4_c_size_t, int(omp_get_default_device(), c_int))
  if (.not. c_associated(ptr)) then; print *, "pf14 FAIL alloc"; stop 2; end if
  call c_f_pointer(ptr, g, [n])
  do i = 1, n; g(i) = real(i, real32); end do
  call kernel(n)
  bad = 0
  do i = 1, n
     w = real(i, real32) + 0.5_real32
     if (abs(g(i) - w) > 1.0e-3) bad = bad + 1
  end do
  print *, "pf14", bad, "mism; g(1)=", g(1), "want 1.5"
  call myfree(ptr, int(omp_get_default_device(), c_int))
contains
  subroutine kernel(n)
    use d14
    implicit none
    integer, intent(in) :: n
    integer :: i
    !$omp declare target
    do concurrent (i = 1:n)
       g(i) = g(i) + 0.5_real32
    end do
  end subroutine kernel
end program pf14
