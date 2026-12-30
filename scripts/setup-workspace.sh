#!/usr/bin/env bash
# Prepares an Amazon Linux 2023 sandbox to build Jubler and stream its GUI
# to a browser (see scripts/web-preview.sh). Idempotent: completed steps are skipped.
set -euo pipefail

cd "$(dirname "$0")/.."

sudo dnf install -y -q \
  cmake ninja-build pkgconf-pkg-config git python3-pip \
  hunspell-devel hunspell-en-US openssl-devel zlib-devel \
  qt6-qtbase-devel qt6-qtsvg-devel qt6-qttools-devel \
  libavformat-free-devel libavcodec-free-devel libavutil-free-devel \
  libswresample-free-devel libavfilter-free-devel libswscale-free-devel \
  libass-devel lcms2-devel zimg-devel libX11-devel mesa-libEGL-devel \
  xorg-x11-server-Xvfb x11vnc

export PKG_CONFIG_PATH=/usr/local/lib64/pkgconfig${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}

if ! pkg-config --exists mpv; then
  python3 -m venv /tmp/mesonenv
  /tmp/mesonenv/bin/pip install -q meson jinja2 markupsafe
  export PATH=/tmp/mesonenv/bin:$PATH

  rm -rf /tmp/libplacebo /tmp/mpv
  git clone -q --depth=1 --branch v7.349.0 --recursive --shallow-submodules \
    https://code.videolan.org/videolan/libplacebo.git /tmp/libplacebo
  (cd /tmp/libplacebo &&
    meson setup build --prefix=/usr/local --libdir=lib64 \
      -Dvulkan=disabled -Ddemos=false -Dtests=false &&
    ninja -C build && sudo /tmp/mesonenv/bin/meson install -C build)

  git clone -q --depth=1 --branch v0.40.0 https://github.com/mpv-player/mpv.git /tmp/mpv
  (cd /tmp/mpv &&
    meson setup build --prefix=/usr/local --libdir=lib64 -Dlibmpv=true \
      -Dcplayer=false -Dlua=disabled -Djavascript=disabled -Dmanpage-build=disabled &&
    ninja -C build && sudo /tmp/mesonenv/bin/meson install -C build)

  echo /usr/local/lib64 | sudo tee /etc/ld.so.conf.d/usrlocal.conf >/dev/null
  sudo ldconfig
fi

if [[ ! -x /opt/websockify/bin/websockify ]]; then
  sudo python3 -m venv /opt/websockify
  sudo /opt/websockify/bin/pip install -q websockify
fi

if [[ ! -d /opt/novnc ]]; then
  sudo git clone -q --depth=1 --branch v1.5.0 https://github.com/novnc/noVNC.git /opt/novnc
fi

cmake -S . -B build -G Ninja
cmake --build build -j"$(nproc)"
