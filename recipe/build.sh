#!/usr/bin/env bash
set -euxo pipefail

# MESON_ARGS already sets -Dbuildtype=release, --prefix, and -Dlibdir.
# The auto features that probe for libhwy, LAMMPS, GROMACS, OpenMM, nblib
# and PLUMED are disabled, so the package does not change with whatever
# the host environment happens to contain.

if [[ "${target_platform}" == osx-* ]]; then
  # The SDK marks floating-point std::from_chars unavailable before
  # macOS 26. conda-forge's libcxx provides it.
  export CXXFLAGS="${CXXFLAGS} -D_LIBCPP_DISABLE_AVAILABILITY"
fi

meson setup builddir \
  ${MESON_ARGS} \
  -Dwith_rpc=true \
  -Dwith_fortran_pots=enabled \
  -Dwith_eigen=true \
  -Dpure_lib=false \
  -Dwith_cache=false \
  -Dwith_tests=false \
  -Dwith_examples=false \
  -Dwith_highway=disabled \
  -Dwith_lammps=disabled \
  -Dwith_gromacs=disabled \
  -Dwith_openmm=disabled \
  -Dwith_nblib=disabled \
  -Dwith_plumed=disabled

meson compile -C builddir -j "${CPU_COUNT:-2}"
meson install -C builddir

# The installed headers and the shared library are the consumer surface.
smoke_bin="${SRC_DIR}/rgpot-link-smoke"
# LDFLAGS carries the conda rpath-link. librgpot needs libgfortran,
# and the linker opens that dependency through rpath-link rather than -L.
"${CXX}" ${CXXFLAGS:-} ${LDFLAGS:-} -std=c++20 \
  "${RECIPE_DIR}/link_smoke.cpp" -o "${smoke_bin}" \
  $(pkg-config --cflags --libs rgpot)
if [ "$(uname)" = "Darwin" ]; then
  DYLD_LIBRARY_PATH="${PREFIX}/lib${DYLD_LIBRARY_PATH:+:${DYLD_LIBRARY_PATH}}" \
    "${smoke_bin}"
else
  LD_LIBRARY_PATH="${PREFIX}/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}" \
    "${smoke_bin}"
fi
