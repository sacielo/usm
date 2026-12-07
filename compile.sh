#!/bin/sh
# Compile commands for the usm project

# C test (Intel offload) – on ng2d
# module load intel/2024.1.0
# icx -O3 -fiopenmp -fopenmp-targets=spir64 test.c -o test_c

# C test (CPU only)
gcc -O2 -fopenmp test.c -o test_c_cpu

# Intel Fortran build (PVC, zero‑copy USM)
# module load intel/2024.1.0
ifx -O3 -qopenmp -fopenmp-targets=spir64 usm_alloc_intel.f90 test_off.f90 -o test_off_intel

# NVIDIA Fortran build (GH200, host‑memory copy)
# module load cuda/13.1 nvidia/26.3
nvfortran -O3 -mp=gpu -gpu=cc90 usm_alloc.f90 test_off.f90 -o test_off_nvidia

# CPU‑only Fortran build (no OpenMP)
gfortran -O2 usm_alloc.f90 test_off.f90 -o test_off_cpu
