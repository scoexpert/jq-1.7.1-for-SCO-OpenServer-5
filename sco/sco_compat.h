/*
 * SCO OpenServer 5.0.7 compatibility header for jq 1.7.1.
 *
 * Force-included (gcc -include) into every translation unit at build time.
 * SCO's pre-C99 <math.h> does not define the INFINITY and NAN macros that
 * jq's src/builtin.c uses at compile time. gcc-3.4.6 provides the values via
 * intrinsics. (The matching isinf/isnormal/setenv/pthread *functions* that
 * SCO's libc lacks are provided by sco_compat.c, linked into libjq.)
 */
#ifndef SCO_COMPAT_H
#define SCO_COMPAT_H

#ifndef INFINITY
#define INFINITY (__builtin_inf())
#endif
#ifndef NAN
#define NAN (__builtin_nan(""))
#endif

#endif /* SCO_COMPAT_H */
