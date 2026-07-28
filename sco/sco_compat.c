/*
 * SCO OpenServer 5.0.7 compatibility shims for jq 1.7.1.
 *
 * SCO's ancient libc/headers are missing several things jq assumes:
 *   - setenv()            (SCO has putenv() only; jq's own fallback is Win32-only)
 *   - isinf(), isnormal() (C99; SCO math.h has them as macros that configure's
 *                          AC_CHECK_FUNCS can't see, so jq references them as
 *                          functions that don't exist as symbols)
 *   - pthread TSD         (jv_dtoa_tsd.c uses pthread keys unconditionally on
 *                          non-Windows; SCO has no working pthreads). jq runs
 *                          single-threaded here, so these are trivial stubs.
 */

#include <stdlib.h>
#include <string.h>
#include <pthread.h>

/* --- setenv via putenv (leaks the string, which is standard/acceptable) --- */
int setenv(const char *name, const char *value, int overwrite) {
  char *s;
  if (!overwrite && getenv(name)) return 0;
  s = (char *)malloc(strlen(name) + strlen(value) + 2);
  if (!s) return -1;
  strcpy(s, name);
  strcat(s, "=");
  strcat(s, value);
  return putenv(s);
}

/* --- C99 float classification (SCO exposes these only as header macros) --- */
int isinf(double x) {
  /* x is +/-inf iff it's not NaN and x-x is NaN */
  return (x == x) && ((x - x) != (x - x));
}

int isnormal(double x) {
  /* finite, non-zero (subnormals ignored -- fine for jq's number formatting) */
  return x != 0.0 && (x == x) && !((x - x) != (x - x));
}

/* --- single-threaded pthread TSD stubs (SCO has no working pthreads) --- */
static void *sco_tsd[64];
static int   sco_tsd_nkeys = 0;

int pthread_key_create(pthread_key_t *key, void (*destr)(void *)) {
  (void)destr;
  if (sco_tsd_nkeys >= 64) return -1;
  *key = sco_tsd_nkeys++;
  sco_tsd[*key] = NULL;
  return 0;
}

void *pthread_getspecific(pthread_key_t key) {
  return sco_tsd[(int)key];
}

int pthread_setspecific(pthread_key_t key, const void *value) {
  sco_tsd[(int)key] = (void *)value;
  return 0;
}

int pthread_once(pthread_once_t *once_control, void (*init_routine)(void)) {
  /* Track control blocks by address so any number of pthread_once vars work. */
  static pthread_once_t *seen[16];
  static int nseen = 0;
  int i;
  for (i = 0; i < nseen; i++)
    if (seen[i] == once_control) return 0;
  if (nseen < 16) seen[nseen++] = once_control;
  init_routine();
  return 0;
}
