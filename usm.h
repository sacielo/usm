/* usm.h - OFF pragma that offloads to the GPU when (and only when) the code is
 * built with OpenMP, plus malloc/free that become shared-USM allocations when
 * (and only when) built with Intel icx. In every other build this header does
 * nothing: malloc/free are untouched, OFF is empty, and no omp.h is included,
 * so the source compiles silently with any C compiler.
 *
 * Usage:
 *   #include <stdio.h>      // all system headers first,
 *   #include <stdlib.h>
 *   #include "usm.h"        // then this one (it redefines malloc/free)
 *
 *   float *a = malloc(n * sizeof *a);          // device-accessible when active
 *   OFF for (int i = 0; i < n; i++) a[i] += 1; // target region when active
 *   free(a);
 *
 * Build:
 *   icx -fiopenmp -fopenmp-targets=spir64 prog.c   // active, offloads, USM malloc
 *   nvc -mp=gpu -gpu=cc90 prog.c                   // active, offloads, plain malloc
 *   gcc -fopenmp prog.c -lm                         // active, offloads (0 devices -> host)
 *   gcc prog.c -lm                                  // inactive, plain C
 *   -DUSM_DISABLE                                   // force inactive
 *
 * Notes:
 *  - OFF is defined when _OPENMP is defined (any compiler). A target region
 *    without any device simply runs on the host, so gcc builds stay correct.
 *  - The malloc redirection is extra: it turns on only with
 *    __INTEL_LLVM_COMPILER, so Intel builds get zero-copy USM allocations.
 *    The preprocessor cannot see -fopenmp-targets, so with -fiopenmp but no
 *    offload target there are 0 devices at run time and malloc falls back to
 *    the host allocator.
 *  - Allocations come from omp_target_alloc_shared (an Intel extension).
 *    Each one is a driver call, so use it for a few large arrays, not for
 *    many small allocations.
 *  - A small registry remembers which pointers came from USM, so free() and
 *    realloc() still work on pointers from other sources (strdup, getline...).
 *  - Not redirected: posix_memalign, aligned_alloc, strdup. Those return
 *    ordinary host memory, which is not valid inside target regions.
 *  - Include this header in every .c file that has target regions: the
 *    "requires" directive must be visible in each translation unit.
 */
#ifndef USM_H
#define USM_H

#include <stdlib.h>
#include <string.h>

#if defined(_OPENMP) && !defined(USM_DISABLE)

#include <omp.h>
#if !defined(__PGI)   /* NVHPC does not support "requires unified_address" */
#pragma omp requires unified_address
#endif
#define OFF _Pragma("omp target teams distribute parallel for")

#if defined(__INTEL_LLVM_COMPILER)
#define USM_ACTIVE 1

typedef struct { void *p; size_t n; int dev; } usm_entry_t;

/* Weak definitions: one shared registry even if several .c files include this. */
__attribute__((weak)) usm_entry_t *usm_tab = NULL;
__attribute__((weak)) size_t usm_cnt = 0;
__attribute__((weak)) size_t usm_cap = 0;

static inline int usm_register(void *p, size_t n, int dev) {
  int ok = 1;
  #pragma omp critical(usm_registry)
  {
    if (usm_cnt == usm_cap) {
      size_t cap = usm_cap ? 2 * usm_cap : 64;
      usm_entry_t *t = (usm_entry_t *)realloc(usm_tab, cap * sizeof *t);
      if (t) { usm_tab = t; usm_cap = cap; } else ok = 0;
    }
    if (ok) {
      usm_tab[usm_cnt].p = p;
      usm_tab[usm_cnt].n = n;
      usm_tab[usm_cnt].dev = dev;
      usm_cnt++;
    }
  }
  return ok;
}

static inline int usm_find(void *p, size_t *n, int *dev, int remove) {
  int found = 0;
  #pragma omp critical(usm_registry)
  {
    for (size_t i = usm_cnt; i-- > 0;) {
      if (usm_tab[i].p == p) {
        if (n)   *n = usm_tab[i].n;
        if (dev) *dev = usm_tab[i].dev;
        if (remove) usm_tab[i] = usm_tab[--usm_cnt];
        found = 1;
        break;
      }
    }
  }
  return found;
}

static inline void *usm_malloc(size_t n) {
  if (omp_get_num_devices() == 0) return malloc(n);
  int dev = omp_get_default_device();
  void *p = omp_target_alloc_shared(n ? n : 1, dev);
  if (p && !usm_register(p, n, dev)) { omp_target_free(p, dev); p = NULL; }
  return p;
}

static inline void *usm_calloc(size_t a, size_t b) {
  if (b && a > (size_t)-1 / b) return NULL;
  void *p = usm_malloc(a * b);
  if (p) memset(p, 0, a * b);
  return p;
}

static inline void usm_free(void *p) {
  size_t n; int dev;
  if (!p) return;
  if (usm_find(p, &n, &dev, 1)) omp_target_free(p, dev);
  else free(p);
}

static inline void *usm_realloc(void *p, size_t n) {
  size_t old; int dev;
  if (!p) return usm_malloc(n);
  if (!usm_find(p, &old, &dev, 0)) return realloc(p, n);
  if (n == 0) { usm_free(p); return NULL; }
  void *q = usm_malloc(n);
  if (!q) return NULL;
  memcpy(q, p, old < n ? old : n);
  usm_free(p);
  return q;
}

#define malloc(n)      usm_malloc(n)
#define calloc(a, b)   usm_calloc(a, b)
#define realloc(p, n)  usm_realloc(p, n)
#define free(p)        usm_free(p)

#endif /* __INTEL_LLVM_COMPILER */

#else

#define OFF

#endif

#endif /* USM_H */
