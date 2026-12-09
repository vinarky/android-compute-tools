#!/usr/bin/env bash
set -euo pipefail

DEPS_PREFIX="${DEPS_PREFIX:-$HOME/r-deps}"
WORK_DIR="/tmp/r-deps-build"
mkdir -p "$DEPS_PREFIX/lib/pkgconfig" "$DEPS_PREFIX/include" "$WORK_DIR"

NPROC="$(nproc)"
HOST="aarch64-linux-android"
COMMON_CFLAGS="-O2 -fPIC -mno-outline-atomics -I$DEPS_PREFIX/include"
COMMON_LDFLAGS="-L$DEPS_PREFIX/lib"

export CC="$TOOLCHAIN_WRAPPER_CC"
export CXX="$TOOLCHAIN_WRAPPER_CXX"
export AR="$NDK_TOOLCHAIN/bin/llvm-ar"
export RANLIB="$NDK_TOOLCHAIN/bin/llvm-ranlib"
export STRIP="$NDK_TOOLCHAIN/bin/llvm-strip"
export PKG_CONFIG=pkg-config
export PKG_CONFIG_LIBDIR="$DEPS_PREFIX/lib/pkgconfig"
export PKG_CONFIG_PATH="$DEPS_PREFIX/lib/pkgconfig"
export PATH="$DEPS_PREFIX/bin:$PATH"

if [ ! -f "$DEPS_PREFIX/.deps_done" ]; then
  # 1. zlib
  if [ ! -f "$DEPS_PREFIX/lib/libz.a" ]; then
    echo "=== Building zlib ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz" -o zlib.tar.gz
    tar -xzf zlib.tar.gz && cd zlib-1.3.1
    CFLAGS="$COMMON_CFLAGS" CHOST="$HOST" ./configure --prefix="$DEPS_PREFIX" --static
    make -j"$NPROC"
    make install
  fi

  # 2. bzip2
  if [ ! -f "$DEPS_PREFIX/lib/libbz2.a" ]; then
    echo "=== Building bzip2 ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://sourceware.org/pub/bzip2/bzip2-1.0.8.tar.gz" -o bzip2.tar.gz
    tar -xzf bzip2.tar.gz && cd bzip2-1.0.8
    make -j"$NPROC" CC="$CC" AR="$AR" RANLIB="$RANLIB" CFLAGS="$COMMON_CFLAGS -D_FILE_OFFSET_BITS=64" libbz2.a
    cp -f bzlib.h "$DEPS_PREFIX/include/"
    cp -f libbz2.a "$DEPS_PREFIX/lib/"
  fi

  # 3. xz (liblzma)
  if [ ! -f "$DEPS_PREFIX/lib/liblzma.a" ]; then
    echo "=== Building xz ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/tukaani-project/xz/releases/download/v5.6.3/xz-5.6.3.tar.xz" -o xz.tar.xz
    tar -xf xz.tar.xz && cd xz-5.6.3
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      --disable-xz --disable-xzdec --disable-lzmadec --disable-lzmainfo --disable-scripts --disable-doc \
      CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 4. pcre2
  if [ ! -f "$DEPS_PREFIX/lib/libpcre2-8.a" ]; then
    echo "=== Building pcre2 ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/PCRE2Project/pcre2/releases/download/pcre2-10.44/pcre2-10.44.tar.gz" -o pcre2.tar.gz
    tar -xzf pcre2.tar.gz && cd pcre2-10.44
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      --enable-pcre2-8 --enable-jit CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 5. libiconv
  if [ ! -f "$DEPS_PREFIX/lib/libiconv.a" ]; then
    echo "=== Building libiconv ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://ftpmirror.gnu.org/libiconv/libiconv-1.17.tar.gz" -o libiconv.tar.gz
    tar -xzf libiconv.tar.gz && cd libiconv-1.17
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 6. ncurses + readline
  if [ ! -f "$DEPS_PREFIX/lib/libncurses.a" ]; then
    echo "=== Building ncurses ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://ftp.gnu.org/gnu/ncurses/ncurses-6.5.tar.gz" -o ncurses.tar.gz
    tar -xzf ncurses.tar.gz && cd ncurses-6.5
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --without-shared --with-normal \
      --without-debug --without-ada --without-cxx-binding --without-tests --without-progs \
      --enable-widec --with-termlib CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install.libs install.includes
    ln -sf libncursesw.a "$DEPS_PREFIX/lib/libncurses.a" || true
    ln -sf libtinfow.a "$DEPS_PREFIX/lib/libtinfo.a" || true
  fi

  if [ ! -f "$DEPS_PREFIX/lib/libreadline.a" ]; then
    echo "=== Building readline ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://ftp.gnu.org/gnu/readline/readline-8.2.tar.gz" -o readline.tar.gz
    tar -xzf readline.tar.gz && cd readline-8.2
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      bash_cv_wcwidth_broken=no CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC" SHLIB_LIBS="-ltinfo"
    make install
  fi

  # 7. OpenSSL + curl
  if [ ! -f "$DEPS_PREFIX/lib/libssl.a" ]; then
    echo "=== Building OpenSSL ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/openssl/openssl/releases/download/openssl-3.4.1/openssl-3.4.1.tar.gz" -o openssl.tar.gz
    tar -xzf openssl.tar.gz && cd openssl-3.4.1
    PATH="$NDK_TOOLCHAIN/bin:$PATH" ANDROID_NDK_ROOT="$ANDROID_NDK_LATEST_HOME" \
      ./Configure android-arm64 -D__ANDROID_API__="${ANDROID_API}" --prefix="$DEPS_PREFIX" --libdir=lib no-shared no-tests
    PATH="$NDK_TOOLCHAIN/bin:$PATH" ANDROID_NDK_ROOT="$ANDROID_NDK_LATEST_HOME" make -j"$NPROC"
    PATH="$NDK_TOOLCHAIN/bin:$PATH" ANDROID_NDK_ROOT="$ANDROID_NDK_LATEST_HOME" make install_sw
  fi

  if [ ! -f "$DEPS_PREFIX/lib/libcurl.a" ]; then
    echo "=== Building curl ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/curl/curl/releases/download/curl-8_23_0/curl-8.23.0.tar.xz" -o curl.tar.xz
    tar -xf curl.tar.xz && cd curl-8.23.0
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      --with-openssl="$DEPS_PREFIX" --with-zlib="$DEPS_PREFIX" --without-libpsl --without-libidn2 \
      --without-brotli --without-zstd --with-ca-fallback CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 8. OpenBLAS
  if [ ! -f "$DEPS_PREFIX/lib/libopenblas.a" ]; then
    echo "=== Building OpenBLAS ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/OpenMathLib/OpenBLAS/releases/download/v0.3.29/OpenBLAS-0.3.29.tar.gz" -o openblas.tar.gz
    tar -xzf openblas.tar.gz && cd OpenBLAS-0.3.29
    OB_ARGS=(
      TARGET=ARMV8 HOSTCC=gcc CC="$CC" FC="$FC" AR="$AR" RANLIB="$RANLIB"
      NO_SHARED=1 NO_CBLAS=0 NO_LAPACK=0 USE_THREAD=1 NUM_THREADS=8
      CFLAGS="$COMMON_CFLAGS" FFLAGS="-O2 -fPIC"
      EXTRALIB="-L$GFORTRAN_LIBDIR -lgfortran -lm" PREFIX="$DEPS_PREFIX"
    )
    make -j"$NPROC" "${OB_ARGS[@]}" libs
    make -j1 "${OB_ARGS[@]}" netlib
    make -j1 "${OB_ARGS[@]}" install
  fi

  touch "$DEPS_PREFIX/.deps_done"
fi

echo "=== R deps ready ==="
ls -lh "$DEPS_PREFIX/lib/"
