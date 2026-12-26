#!/usr/bin/bash
# Compila rustdesk-git para varias microarquitecturas x86-64.
#
#   ./build-multiarch.sh                 # las 4: x86-64-v3 x86-64-v4 znver4 znver5
#   ./build-multiarch.sh znver5          # solo una
#   CLEAN=1 ./build-multiarch.sh         # descarta el BUILDDIR de cada arch antes de empezar
#
# Cada arch usa su propio BUILDDIR y su propia cache binaria de vcpkg, para que
# no se reutilicen objetos compilados con otro -march. Las descargas (SRCDEST)
# sí se comparten.
#
# Los binarios que corren en ESTA maquina (bootstrap de vcpkg, frb_codegen) se
# compilan sin -march del target; ver los `env -u CFLAGS ...` del PKGBUILD.

set -euo pipefail

_base="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
_out="${_base}/out"
_cache="${_base}/.cache"
_arches=("$@")
[ "${#_arches[@]}" -gt 0 ] || _arches=('x86-64-v3' 'x86-64-v4' 'znver4' 'znver5')

grep -q -- '-march=native' /etc/makepkg.conf ||
  echo "aviso: /etc/makepkg.conf no tiene -march=native; revisa que el sed sustituya algo" >&2

for _arch in "${_arches[@]}"; do
  printf '\n\033[1;34m==> %s\033[0m\n' "${_arch}"

  gcc -march="${_arch}" -E -x c /dev/null > /dev/null 2>&1 || {
    echo "gcc no conoce -march=${_arch}, se omite" >&2
    continue
  }

  _conf="${_cache}/makepkg-${_arch}.conf"
  _pkgdest="${_out}/${_arch}"
  _builddir="${_cache}/build/${_arch}"
  _vcbin="${_cache}/vcpkg-bin/${_arch}"

  [ -z "${CLEAN:-}" ] || rm -rf "${_builddir}"
  mkdir -p "${_cache}" "${_pkgdest}" "${_builddir}" "${_vcbin}" "${_cache}/src"

  sed -e "s/-march=native/-march=${_arch}/g" /etc/makepkg.conf > "${_conf}"
  cat >> "${_conf}" << EOF

# --- build-multiarch.sh (${_arch}) ---
RUSTFLAGS="-C target-cpu=${_arch}"
PKGDEST="${_pkgdest}"
SRCDEST="${_cache}/src"
BUILDDIR="${_builddir}"
EOF

  # RUSTFLAGS tambien en el entorno: no todas las versiones de makepkg lo exportan
  # desde makepkg.conf, y cargo solo lo lee del entorno.
  RUSTFLAGS="-C target-cpu=${_arch}" \
  VCPKG_DEFAULT_BINARY_CACHE="${_vcbin}" \
  VCPKG_BINARY_SOURCES="clear;files,${_vcbin},readwrite" \
  makepkg --config "${_conf}" -f --noconfirm 2>&1 | tee "${_pkgdest}/build.log"

  # Los 4 paquetes se llaman igual; el sufijo evita confundirlos al copiarlos fuera.
  for _pkg in "${_pkgdest}"/*.pkg.tar.zst; do
    [ -e "${_pkg}" ] || continue
    case "${_pkg}" in *"-${_arch}.pkg.tar.zst") continue;; esac
    mv -v "${_pkg}" "${_pkg%.pkg.tar.zst}-${_arch}.pkg.tar.zst"
  done
done

printf '\n\033[1;32mListo.\033[0m Paquetes en %s:\n' "${_out}"
find "${_out}" -name '*.pkg.tar.zst' -printf '  %p\n' | sort
