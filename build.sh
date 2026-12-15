#!/bin/sh
# Build jq 1.7.1 natively on SCO OpenServer 5.0.7.
#
# Run this script ON the SCO machine, in a writable directory. The two
# compat shim files (sco/sco_compat.h, sco/sco_compat.c) must sit next to
# this script (they ship in this repo).
#
# Required:
#   GCC 3.4 or later (built with gcc-3.4.6). No C++ needed.
#   /usr/gnu/bin/gmake, bash (used as the configure shell), /usr/ccs/bin/ar.
#   curl or wget, OR drop jq-1.7.1.tar.gz next to this script.
#
# Output: ./jq-1.7.1/jq — a single, self-contained ~880 KB stripped binary.
#   Dynamic deps: /usr/lib/libc.so.1 and /usr/lib/libm.so.1 only, both stock
#   SCO 5.0.7. Static libjq + bundled oniguruma (regex) are inside the binary.

set -e

# Root's umask on the build box is 0077, and a non-login shell never reads
# /etc/profile, where SCO sets it to 022. Anything built and tarred here comes
# out unreadable to every user but root unless this is set.
umask 022

SCRIPT_DIR=`cd \`dirname "$0"\` && pwd`
VERSION=1.7.1
TARBALL=jq-${VERSION}.tar.gz
SRCDIR=jq-${VERSION}

# jq is C99 — SCO's native gcc 2.95.3 won't do. Prefer gcc-3.4.6 (what this
# was built and tested with). Override with GCC= or CC= if yours differs.
if [ -n "$GCC" ]; then
    CC="$GCC"
elif [ -z "$CC" ]; then
    if which gcc-3.4.6 >/dev/null 2>&1; then
        CC=gcc-3.4.6
    else
        CC=gcc
    fi
fi
export CC

# /usr/local/bin first: that's where gcc-3.4.6, bash and curl live.
PATH=/usr/local/bin:/usr/gnu/bin:/usr/ccs/bin:/usr/bin:/bin
export PATH

# SCO's stock /bin/rm fails autoconf's overly-strict check (same as curl).
ACCEPT_INFERIOR_RM_PROGRAM=yes
export ACCEPT_INFERIOR_RM_PROGRAM

if [ ! -f "$TARBALL" ]; then
    echo "Fetching $TARBALL..."
    URL="https://github.com/jqlang/jq/releases/download/jq-${VERSION}/${TARBALL}"
    if which curl >/dev/null 2>&1; then
        curl -kLo "$TARBALL" "$URL"
    elif which wget >/dev/null 2>&1; then
        wget --no-check-certificate -O "$TARBALL" "$URL"
    else
        echo "ERROR: no curl or wget. Drop $TARBALL next to this script." >&2
        exit 1
    fi
fi

if [ ! -d "$SRCDIR" ]; then
    echo "Unpacking $TARBALL..."
    gzip -dc "$TARBALL" | tar xf -
fi

# Absolute bash path — must be absolute, or config.status gets a "#!bash"
# shebang the kernel can't resolve, and the JQ_CONFIG-generating rule (which
# runs ./config.status) silently produces an empty src/config_opts.inc,
# breaking the build with "JQ_CONFIG undeclared".
BASH_ABS=`which bash 2>/dev/null`
if [ -z "$BASH_ABS" ]; then
    echo "ERROR: bash is required (absolute path) as the configure shell." >&2
    exit 1
fi

cp "$SCRIPT_DIR/sco/sco_compat.h" "$SRCDIR/sco_compat.h"
cp "$SCRIPT_DIR/sco/sco_compat.c" "$SRCDIR/sco_compat.c"

cd "$SRCDIR"

echo "Configuring..."
# --disable-shared --enable-static : bake libjq into the jq binary (no
#     libjq.so runtime dependency -- one self-contained file).
# --disable-maintainer-mode : never try to regenerate parser.c/lexer.c
#     (the tarball ships them; regenerating would need flex/bison).
# oniguruma (regex) is built from the bundled copy automatically.
CONFIG_SHELL="$BASH_ABS" CC="$CC" CFLAGS="-O2 -std=gnu99" "$BASH_ABS" ./configure \
    --disable-shared --enable-static --disable-maintainer-mode \
    --prefix=/usr/local/jq-${VERSION}

# Force-include the compat header so INFINITY / NAN (absent from SCO's
# pre-C99 math.h) are defined when src/builtin.c compiles.
COMPAT_CPPFLAGS="-include `pwd`/sco_compat.h"

echo "Building (compiles jq + bundled oniguruma; the final jq link is"
echo "expected to fail here — the compat object isn't in libjq yet)..."
gmake CPPFLAGS="$COMPAT_CPPFLAGS" || true

if [ ! -f .libs/libjq.a ]; then
    echo "ERROR: libjq.a was not built — build failed before the link step." >&2
    exit 1
fi

echo "Adding SCO compat shims (setenv, isinf, isnormal, single-threaded"
echo "pthread-TSD stubs) into libjq, then relinking jq..."
$CC -O2 -std=gnu99 -c sco_compat.c -o sco_compat.o
ar r .libs/libjq.a sco_compat.o
gmake CPPFLAGS="$COMPAT_CPPFLAGS" jq

echo "Stripping..."
strip "$SCRIPT_DIR/$SRCDIR/jq" 2>/dev/null || true

ls -l "$SCRIPT_DIR/$SRCDIR/jq"
echo
echo "Built: $SCRIPT_DIR/$SRCDIR/jq  (single self-contained binary)"
echo
echo "Install: cp $SRCDIR/jq /usr/local/bin/jq"
echo
echo "Test:  jq --version"
echo "       echo '{\"a\":[1,2,3]}' | jq '.a | add'"
