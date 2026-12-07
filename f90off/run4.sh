#!/bin/bash
#SBATCH -N 1
#SBATCH -t 0:05:00
#SBATCH -p test
#SBATCH -J pia4
#SBATCH -o /dss/dsshome1/07/di52vum/bits/publishSomeDay/doconcurrent/pia/pia4.out
cd /dss/dsshome1/07/di52vum/bits/publishSomeDay/doconcurrent/pia
source ../env.sh >/dev/null 2>&1
export PATH=/dss/lrzsys/sys/spack/release/sles15.5/26.0.0/opt/x86_64/intel-oneapi-compilers/2026.1.0-none-kaupjjs/compiler/2026.1/bin:$PATH
export OMP_TARGET_OFFLOAD=MANDATORY
echo "node: $(hostname)"
echo "=== fD (INFO=15) ==="
LIBOMPTARGET_INFO=15 timeout 180 ./fD 2>&1 | grep -E "^ fD|Entering OpenMP kernel|tofrom|to\(|from\(|firstprivate|alloc\(|mappings table" | head -30
echo "rc=$?"
echo ALLDONE
