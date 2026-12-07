#!/bin/bash
#SBATCH -N 1
#SBATCH -t 0:10:00
#SBATCH -p test
#SBATCH -J pia3
#SBATCH -o /dss/dsshome1/07/di52vum/bits/publishSomeDay/doconcurrent/pia/pia3.out
cd /dss/dsshome1/07/di52vum/bits/publishSomeDay/doconcurrent/pia
source ../env.sh >/dev/null 2>&1
export PATH=/dss/lrzsys/sys/spack/release/sles15.5/26.0.0/opt/x86_64/intel-oneapi-compilers/2026.1.0-none-kaupjjs/compiler/2026.1/bin:$PATH
export OMP_TARGET_OFFLOAD=MANDATORY
echo "node: $(hostname)"
IFXFLAGS="-O3 -qopenmp -fopenmp-target-do-concurrent -fopenmp-targets=spir64"
for f in fA fB fD fE; do
  ifx $IFXFLAGS $f.f90 -o $f 2> $f.build.log || { echo "BUILD FAIL $f"; head -5 $f.build.log; continue; }
done
icx -O2 ../unia/test.c -o fF -fiopenmp -fopenmp-targets=spir64 2> fF.build.log || { echo "BUILD FAIL fF"; head -5 fF.build.log; }
run() {
  echo "=== $1 (INFO=$2) ==="
  LIBOMPTARGET_INFO=$2 timeout 180 ./$1 2>&1 | grep -E "^ f[A-F]|Entering OpenMP kernel|tofrom|to\(|from\(|firstprivate|alloc\(|mappings table" | head -40
  echo "rc=$?"
}
run fA 15
run fB 15
run fD 15
run fE 15
run fF 15
echo "=== pf6 rerun (INFO=63, head 40) ==="
LIBOMPTARGET_INFO=63 timeout 180 ./pf6 2>&1 | head -40
echo ALLDONE
