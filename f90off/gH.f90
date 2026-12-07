! gH: external MODULE procedure, 2 USM arrays + scalar, assumed-size args (real code shape)
program gH
  use, intrinsic :: iso_fortran_env, only: real32
  use omp_lib
  use kern_mod
  implicit none
  !$omp requires unified_address
  integer, parameter :: n = 200000
  real(real32), allocatable :: a(:), b(:)
  integer :: i, bad, ios
  real(real32) :: w
  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): a)
  allocate(a(n), stat=ios)
  !$omp allocators allocate(allocator(omp_target_shared_mem_alloc): b)
  allocate(b(n), stat=ios)
  if (ios /= 0) then; print *, "gH FAIL alloc"; stop 2; end if
  do i = 1, n
     a(i) = real(i, real32)
     b(i) = 0.0_real32
  end do
  call axpy(a, b, n, 2.0_real32)
  bad = 0
  do i = 1, n
     w = 2.0_real32*real(i, real32)
     if (abs(b(i) - w) > 1.0e-2) bad = bad + 1
  end do
  print *, "gH", bad, "mism; b(10)=", b(10), "want 20.0"
  deallocate(a); deallocate(b)
end program gH
