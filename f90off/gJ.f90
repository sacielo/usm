! gJ: gH + called on SLICES (strided/offset views) + repeated kernels, perf
program gJ
  use, intrinsic :: iso_fortran_env, only: real32
  use omp_lib
  use kern_mod
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 200000, nrep = 100
  real(real32), allocatable :: a(:), b(:)
  integer :: i, bad, ios, r
  real(real32) :: w
  real(8) :: t0, t1
  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
  allocate(a(n), stat=ios)
  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): b)
  allocate(b(n), stat=ios)
  if (ios /= 0) then; print *, "gJ FAIL alloc"; stop 2; end if
  a = 1.0_real32
  b = 0.0_real32
  call axpy(a(1:n:2), b(1:n:2), (n+1)/2, 3.0_real32)   ! STRIDED slice
  bad = 0
  do i = 1, n, 2
     if (abs(b(i) - 3.0_real32) > 1.0e-3) bad = bad + 1
  end do
  print *, "gJ stride:", bad, "mism; b(1)=", b(1), "b(3)=", b(3)
  t0 = omp_get_wtime()
  do r = 1, nrep
     call axpy(a, b, n, 1.0_real32)
  end do
  t1 = omp_get_wtime()
  print "(a,i5,a,f9.4,a)", "  ", nrep, " kernels: ", t1-t0, " s total"
  deallocate(a); deallocate(b)
end program gJ
