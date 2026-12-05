# jq 1.7.1 for SCO OpenServer 5

A working build of [jq 1.7.1](https://jqlang.github.io/jq/) (December 2023),
the command-line JSON processor, for **SCO OpenServer 5.0.7**.

```
$ echo '{"user":{"name":"sco","ids":[3,1,2]}}' | jq '.user.ids | sort'
[
  1,
  2,
  3
]

$ curl -s https://api.github.com/repos/jqlang/jq | jq '.stargazers_count'
```

Pairs naturally with [curl for SCO](https://github.com/tachytelic/curl-7.88.1-for-SCO-OpenServer-5):
fetch JSON from a modern HTTPS REST API and slice it up, right on the SCO box.

## Install

> **Fresh SCO box?** Install [curl with TLS](https://github.com/tachytelic/curl-7.88.1-for-SCO-OpenServer-5)
> first — the only file that needs `scp`. After that everything, including
> this, fetches over HTTPS from GitHub.

Single, self-contained binary — static `libjq` and the bundled **oniguruma**
regex engine are inside it. Just drop it on `PATH`:

```sh
# On the SCO box (needs curl 7.88.1 installed — see curl-sco):
/usr/local/bin/curl -LO https://github.com/tachytelic/jq-1.7.1-for-SCO-OpenServer-5/releases/download/v1.0.0/jq
chmod +x jq
mv jq /usr/local/bin/jq
jq --version          # -> jq-1.7.1
```

The binary dynamically links `/usr/lib/libc.so.1` and `/usr/lib/libm.so.1`
only — both stock SCO 5.0.7. **No external runtime dependencies.** ~880 KB.

## What works

Everything jq normally does. Verified against jq's own test suite —
**all functional tests pass** (the only non-passing entries need on-disk
test *module* fixtures the standalone runner doesn't set up; core, regex,
math and I/O are 100%):

- Full filter language: pipes, `map`/`select`/`reduce`/`foreach`, path
  expressions, `//`, `?`, `try/catch`, string interpolation, `@base64`/
  `@csv`/`@json`/etc.
- **Regex** via bundled oniguruma: `test`, `match`, `capture`, `scan`,
  `splits`, `sub`/`gsub`.
- **Exact number handling** (the 1.7 decNumber/dtoa literal preservation):
  `echo 3.141592653589793 | jq .` round-trips exactly.
- **Modules**: `import`/`include` with `-L <path>`.
- `env`/`$ENV`, `input`/`inputs`, `--stream`, `--slurp`, `--raw-output`, etc.

## The SCO porting story

jq is clean C99, but SCO 5.0.7's late-1990s libc/headers are missing a few
things jq assumes. The fixes live in `sco/sco_compat.{c,h}` and are wired in
by `build.sh` — **no changes to jq's own source**:

| Missing on SCO | Fix |
|---|---|
| `INFINITY`, `NAN` macros (pre-C99 `<math.h>`) | Defined via gcc intrinsics in `sco_compat.h`, force-included at compile time |
| `isinf()`, `isnormal()` as linkable symbols (SCO has them only as header macros `configure` can't detect) | Real functions in `sco_compat.c` |
| `setenv()` (SCO libc has `putenv` only; jq's own fallback is Win32-only) | Implemented via `putenv` in `sco_compat.c` |
| Working **pthreads** (jq's dtoa code uses thread-local storage unconditionally) | Single-threaded `pthread_key_create`/`getspecific`/`setspecific`/`once` stubs — jq runs single-threaded here, so these are exact |

Two build-environment quirks also matter and are handled in `build.sh`:

- **`ACCEPT_INFERIOR_RM_PROGRAM=yes`** — SCO's `/bin/rm` fails autoconf's
  overly-strict check (same as the curl build).
- **Absolute `bash` path for `CONFIG_SHELL`** — a relative `bash` gives
  `config.status` a `#!bash` shebang the kernel can't resolve, which
  silently empties the generated `src/config_opts.inc` and breaks the build
  with a confusing `JQ_CONFIG undeclared`.

## Building from source

You probably don't need to — the release binary is what `build.sh` produces.
Native build on SCO.

### Requirements

- **GCC 3.4+** (built with `gcc-3.4.6`; SCO's native 2.95.3 is C89-only and
  won't do). `build.sh` prefers `gcc-3.4.6` on `PATH`; override with `GCC=`.
- `/usr/gnu/bin/gmake`, **bash**, `/usr/ccs/bin/ar`.

### Build

```sh
cd jq-sco
./build.sh
```

Fetches `jq-1.7.1.tar.gz` from GitHub, configures a static build, compiles
jq + bundled oniguruma, splices in the SCO compat shims, links, strips.
Output: `jq-1.7.1/jq`.

## Repository layout

```
build.sh                 Native-build script (run on SCO)
sco/
  sco_compat.h           INFINITY/NAN for pre-C99 math.h (force-included)
  sco_compat.c           setenv, isinf, isnormal, pthread-TSD stubs
prebuilt/
  jq                     ~880 KB self-contained binary  ← ships via Releases
LICENSE                  MIT (build script + shims)
README.md                This file
```

The binary ships via the **[Releases](../../releases)** page.

## License

jq is © Stephen Dolan and contributors, under the
[MIT-style jq license](https://github.com/jqlang/jq/blob/master/COPYING).
The bundled oniguruma regex engine is BSD-2-Clause. The prebuilt binary is
upstream jq 1.7.1 with **no source changes** — only the external compat
shims and build flags described above.

The build script and compat shims in this repo are released under the MIT
license — see [LICENSE](LICENSE).

## See also

- [curl 7.88.1 for SCO](https://github.com/tachytelic/curl-7.88.1-for-SCO-OpenServer-5)
  — fetch JSON from HTTPS APIs to pipe into jq.
- [More SCO OpenServer 5 binaries](https://scoexpert.com/guides/sco-openserver-5-binaries/)
  — the hub.
