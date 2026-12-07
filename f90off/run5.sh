#!/bin/bash
#SBATCH -N 1
#SBATCH -t 5
#SBATCH -p test
#SBATCH -J pia5 -o pia5.out -e pia5.err

source ../env.sh >/dev/null 2>&1
export OMP_TARGET_OFFLOAD=MANDATORY
echo "node: $(hostname)"
IFXFLAGS="-O3 -qopenmp -fopenmp-target-do-concurrent -fopenmp-targets=spir64"
for f in fG fH fI; do
  ifx $IFXFLAGS $f.f90 -o $f 2> $f.build.log || { echo "BUILD FAIL $f"; head -6 $f.build.log; }
done
echo "--- correctness ---"
for f in fG fH fI; do timeout 180 ./$f 2>&1 | grep -E "^ f[A-Z]"; done
echo "--- copy traffic (INFO=63, copies only) ---"
for f in fA fB fD fE fG fH fI; do
  echo "== $f =="
  LIBOMPTARGET_INFO=63 timeout 180 ./$f 2>&1 | grep -E "Copying data|^ f[A-Z]" | head -12
done
echo "--- C baseline fF raw ---"
ifx /dev/null 2>/dev/null; timeout 180 ./fF 2>&1 | tail -3
LIBOMPTARGET_INFO=63 timeout 180 ./fF 2>&1 | grep -E "Copying data|mism" | head -12
echo ALLDONE
