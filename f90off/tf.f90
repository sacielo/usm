! tf: perf harness - same kernel, USM vs host allocator, NREP kernel calls
program tf
  use, intrinsic :: iso_fortran_env, only: real32
  use omp_lib
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 2000000, nrep = 100
  real(real32), allocatable :: a(:)
  integer :: i, r
  real(8) :: ta, tb, tc
  real(real32) :: sink
  character(len=8) :: mode
  call get_command_argument(1, mode)
  if (trim(mode) == 'usm') then
     !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
     allocate(a(n))
  else
     !$omp allocators allocate(allocator(omp_default_mem_alloc): a)
     allocate(a(n))
  end if
  a = 1.0_real32
  call kernel(a, n)
  ta = omp_get_wtime()
  do r = 1, nrep
     call kernel(a, n)
  end do
  tb = omp_get_wtime()
  sink = a(1)              ! host read = sync point
  tc = omp_get_wtime()
  print "(a,a,i8,a,i4,a,f9.3,a,f9.5,a,f9.3,a)", trim(mode), ": n=", n, " reps=", nrep, &
        " loop=", tb-ta, " +sync=", tc-tb, " total=", tc-ta, " s"
  print "(a,f10.6,a)", "  per kernel incl sync: ", (tc-ta)/nrep, " s"
  print *, "check a(1)=", a(1), sink
  deallocate(a)
contains
  subroutine kernel(a, n)
    implicit none
    integer, intent(in) :: n
    real(real32), intent(inout) :: a(:)
    integer :: i
    !$omp declare target
    do concurrent (i = 1:n)
       a(i) = a(i) + 0.5_real32
    end do
  end subroutine kernel
end program tf
