#!/bin/sh
# build.sh - build the C and Fortran tests for the three toolchains.
# Run:  ./build.sh intel | nvidia | cpu | c-intel
#
#   c-intel : C test, Intel ifx + OpenMP offload to spir64 (PVC)
#   intel   : Fortran test, Intel ifx 2026.1 + OpenMP offload to spir64 (PVC)
#             -> usm_alloc_intel.f90: shared USM, target regions are zero-copy
#   nvidia  : Fortran test, NVIDIA nvfortran 26.3 + OpenMP offload to cc90
#             (GH200) -> usm_alloc is plain host memory, copies ride C2C
#   cpu     : Fortran test, gfortran, no OpenMP - verifies the source stays
#             a normal program when offload is not involved

set -e
cd "$(dirname "$0")"

case "${1:-}" in
c-intel)
   icx -O3 -fiopenmp -fopenmp-targets=spir64 test.c -o test_c
   ;;
intel)
   ifx -O3 -qopenmp -fopenmp-targets=spir64 usm_alloc_intel.f90 test_off.f90 -o test_off
   ;;
nvidia)
   nvfortran -O3 -mp=gpu -gpu=cc90 usm_alloc.f90 test_off.f90 -o test_off
   ;;
cpu)
   gfortran -O2 usm_alloc.f90 test_off.f90 -o test_off
   ;;
*)
   echo "usage: $0 {c-intel|intel|nvidia|cpu}" >&2
   exit 1
   ;;
esac
echo "built test binary, run it directly"
