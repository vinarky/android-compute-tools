#!/usr/bin/env bash
set -euo pipefail

DEPS_PREFIX="${DEPS_PREFIX:-$HOME/tectonic-deps}"
WORK_DIR="/tmp/tectonic-deps-build"
mkdir -p "$DEPS_PREFIX/lib/pkgconfig" "$DEPS_PREFIX/include" "$WORK_DIR"

NPROC="$(nproc)"
HOST="aarch64-linux-android"
COMMON_CFLAGS="-O2 -fPIC -mno-outline-atomics -I$DEPS_PREFIX/include -I$DEPS_PREFIX/include/freetype2"
COMMON_CXXFLAGS="-O2 -fPIC -mno-outline-atomics -I$DEPS_PREFIX/include -I$DEPS_PREFIX/include/freetype2"
COMMON_LDFLAGS="-L$DEPS_PREFIX/lib"
export CPPFLAGS="-I$DEPS_PREFIX/include -I$DEPS_PREFIX/include/freetype2"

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

  # 2. libpng
  if [ ! -f "$DEPS_PREFIX/lib/libpng16.a" ]; then
    echo "=== Building libpng ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://downloads.sourceforge.net/project/libpng/libpng16/1.6.44/libpng-1.6.44.tar.xz" -o libpng.tar.xz
    tar -xf libpng.tar.xz && cd libpng-1.6.44
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      --enable-arm-neon=on CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 3. OpenSSL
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

  # 4. expat
  if [ ! -f "$DEPS_PREFIX/lib/libexpat.a" ]; then
    echo "=== Building expat ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/libexpat/libexpat/releases/download/R_2_6_4/expat-2.6.4.tar.xz" -o expat.tar.xz
    tar -xf expat.tar.xz && cd expat-2.6.4
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      --without-examples --without-tests --without-docbook CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 5. freetype
  if [ ! -f "$DEPS_PREFIX/lib/libfreetype.a" ]; then
    echo "=== Building freetype ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://downloads.sourceforge.net/project/freetype/freetype2/2.13.3/freetype-2.13.3.tar.xz" -o freetype.tar.xz
    tar -xf freetype.tar.xz && cd freetype-2.13.3
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      --with-zlib=yes --with-png=yes --with-harfbuzz=no --with-bzip2=no --with-brotli=no \
      ZLIB_CFLAGS="-I$DEPS_PREFIX/include" ZLIB_LIBS="-L$DEPS_PREFIX/lib -lz" \
      LIBPNG_CFLAGS="-I$DEPS_PREFIX/include" LIBPNG_LIBS="-L$DEPS_PREFIX/lib -lpng16 -lz" \
      CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 6. fontconfig
  if [ ! -f "$DEPS_PREFIX/lib/libfontconfig.a" ]; then
    echo "=== Building fontconfig ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://www.freedesktop.org/software/fontconfig/release/fontconfig-2.15.0.tar.xz" -o fontconfig.tar.xz
    tar -xf fontconfig.tar.xz && cd fontconfig-2.15.0
    ./configure --host="$HOST" --prefix="$DEPS_PREFIX" --disable-shared --enable-static \
      --disable-docs --disable-nls --sysconfdir="$DEPS_PREFIX/etc" --localstatedir="$DEPS_PREFIX/var" \
      FREETYPE_CFLAGS="-I$DEPS_PREFIX/include/freetype2" FREETYPE_LIBS="-L$DEPS_PREFIX/lib -lfreetype -lpng16 -lz" \
      EXPAT_CFLAGS="-I$DEPS_PREFIX/include" EXPAT_LIBS="-L$DEPS_PREFIX/lib -lexpat" \
      CFLAGS="$COMMON_CFLAGS" LDFLAGS="$COMMON_LDFLAGS"
    make -j"$NPROC"
    make install
  fi

  # 7. graphite2
  if [ ! -f "$DEPS_PREFIX/lib/libgraphite2.a" ]; then
    echo "=== Building graphite2 ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/silnrsi/graphite/releases/download/1.3.14/graphite2-1.3.14.tgz" -o graphite2.tgz
    tar -xzf graphite2.tgz && cd graphite2-1.3.14
    cmake -B build -G Ninja \
      -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
      -DCMAKE_SYSTEM_NAME=Android \
      -DCMAKE_SYSTEM_VERSION="${ANDROID_API}" \
      -DCMAKE_ANDROID_ARCH_ABI=arm64-v8a \
      -DCMAKE_ANDROID_NDK="$ANDROID_NDK_LATEST_HOME" \
      -DCMAKE_C_COMPILER="$CC" \
      -DCMAKE_CXX_COMPILER="$CXX" \
      -DCMAKE_INSTALL_PREFIX="$DEPS_PREFIX" \
      -DBUILD_SHARED_LIBS=OFF \
      -DCMAKE_POSITION_INDEPENDENT_CODE=ON
    cmake --build build -j"$NPROC"
    cmake --install build
  fi

  # 8. ICU4C (host tools + Android static cross-build)
  if [ ! -f "$DEPS_PREFIX/lib/libicuuc.a" ]; then
    echo "=== Building ICU4C ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/unicode-org/icu/releases/download/release-76-1/icu4c-76_1-src.tgz" -o icu.tgz
    tar -xzf icu.tgz
    mkdir -p icu-host && cd icu-host
    CC=gcc CXX=g++ AR=ar RANLIB=ranlib CFLAGS="-O2" CXXFLAGS="-O2" LDFLAGS="" \
      ../icu/source/configure --disable-samples --disable-tests --disable-extras
    make -j"$NPROC"
    cd "$WORK_DIR"
    mkdir -p icu-android && cd icu-android
    CFLAGS="$COMMON_CFLAGS" CXXFLAGS="$COMMON_CXXFLAGS" LDFLAGS="$COMMON_LDFLAGS" \
      ../icu/source/configure --host="$HOST" --prefix="$DEPS_PREFIX" \
      --with-cross-build="$WORK_DIR/icu-host" \
      --enable-static --disable-shared --disable-samples --disable-tests --disable-extras --disable-tools
    make -j"$NPROC"
    make install
  fi

  # 9. harfbuzz (with freetype + graphite2 + icu)
  if [ ! -f "$DEPS_PREFIX/lib/libharfbuzz.a" ]; then
    echo "=== Building harfbuzz ==="
    cd "$WORK_DIR"
    curl -fSL --retry 3 "https://github.com/harfbuzz/harfbuzz/releases/download/10.1.0/harfbuzz-10.1.0.tar.xz" -o harfbuzz.tar.xz
    tar -xf harfbuzz.tar.xz && cd harfbuzz-10.1.0
    cat <<EOF > /tmp/meson-android-cross.txt
[binaries]
c = '$CC'
cpp = '$CXX'
ar = '$AR'
strip = '$STRIP'
pkg-config = 'pkg-config'

[properties]
pkg_config_libdir = '$DEPS_PREFIX/lib/pkgconfig'

[host_machine]
system = 'android'
cpu_family = 'aarch64'
cpu = 'aarch64'
endian = 'little'
EOF
    meson setup build --cross-file /tmp/meson-android-cross.txt \
      --prefix="$DEPS_PREFIX" --libdir=lib --default-library=static \
      -Dfreetype=enabled -Dgraphite2=enabled -Dicu=enabled -Dglib=disabled -Dgobject=disabled \
      -Dcairo=disabled -Dtests=disabled -Ddocs=disabled -Dutilities=disabled \
      -Dc_args="$COMMON_CFLAGS" -Dcpp_args="$COMMON_CXXFLAGS" -Dcpp_link_args="$COMMON_LDFLAGS"
    ninja -C build -j"$NPROC"
    ninja -C build install
  fi

  touch "$DEPS_PREFIX/.deps_done"
fi

echo "=== Tectonic deps ready ==="
ls -lh "$DEPS_PREFIX/lib/"
ls -lh "$DEPS_PREFIX/lib/pkgconfig/"
