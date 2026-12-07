#!/bin/bash
#SBATCH -N 1
#SBATCH -t 0:10:00
#SBATCH -p test
#SBATCH -J pia2
#SBATCH -o /dss/dsshome1/07/di52vum/bits/publishSomeDay/doconcurrent/pia/pia2.out
cd /dss/dsshome1/07/di52vum/bits/publishSomeDay/doconcurrent/pia
source ../env.sh >/dev/null 2>&1
export PATH=/dss/lrzsys/sys/spack/release/sles15.5/26.0.0/opt/x86_64/intel-oneapi-compilers/2026.1.0-none-kaupjjs/compiler/2026.1/bin:$PATH
export OMP_TARGET_OFFLOAD=MANDATORY
echo "node: $(hostname)"
for f in pf2 pf6 pf8 pf9; do
  ifx -O3 -qopenmp -fopenmp-target-do-concurrent -fopenmp-targets=spir64 $f.f90 -o $f 2> $f.build2.log || { echo "BUILD FAIL $f"; cat $f.build2.log; continue; }
  echo "=== $f (LIBOMPTARGET_INFO=15) ==="
  LIBOMPTARGET_INFO=15 timeout 120 ./$f 2>&1 | grep -E "^ pf|Entering OpenMP kernel|tofrom|to\(|from|firstprivate|alloc\(|mappings table empty" | head -25
done
echo ALLDONE
