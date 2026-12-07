! perf: same OFF pragma, (A) descriptor+host alloc  vs  (B) assumed-size+USM
module pk
  use, intrinsic :: iso_fortran_env, only: real32
  implicit none
contains
  subroutine k_desc(a, n)          ! descriptor route (forces copies for host mem)
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(:)
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       a(i) = a(i) + 0.5_real32
    end do
  end subroutine k_desc
  subroutine k_ptr(a, n)           ! raw-address route (zero copy for USM mem)
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(*)
    integer :: i
    !$omp target teams distribute parallel do
    do i = 1, n
       a(i) = a(i) + 0.5_real32
    end do
  end subroutine k_ptr
end module pk

program perf
  use, intrinsic :: iso_fortran_env, only: real32
  use omp_lib
  use pk
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 2000000, nrep = 50
  real(real32), allocatable :: ah(:), au(:)
  integer :: r, ios
  real(8) :: t0, t1
  !$omp allocators allocate(allocator(omp_default_mem_alloc): ah)
  allocate(ah(n), stat=ios)
  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): au)
  allocate(au(n), stat=ios)
  ah = 1.0_real32; au = 1.0_real32
  call k_desc(ah, n); call k_ptr(au, n)
  t0 = omp_get_wtime()
  do r = 1, nrep; call k_desc(ah, n); end do
  t1 = omp_get_wtime(); ah(1) = ah(1)
  print "(a,f9.4,a,f10.4,a)", "  descriptor+host : ", t1-t0, " s -> ", (t1-t0)/nrep, " s/kernel"
  t0 = omp_get_wtime()
  do r = 1, nrep; call k_ptr(au, n); end do
  t1 = omp_get_wtime()
  print "(a,f9.4,a,f10.4,a)", "  assumsz+USM     : ", t1-t0, " s -> ", (t1-t0)/nrep, " s/kernel"
  print *, "check:", ah(1), au(1)
  deallocate(ah); deallocate(au)
end program perf
