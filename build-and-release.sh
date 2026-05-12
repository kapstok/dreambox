#!/bin/bash

SHADE_COMPILER=deps/glslang/build/StandAlone/glslangValidator
SHADE_DIR=build/dreambox/content/shaders

set -e

pushd deps/glslang
./update_glslang_sources.py
mkdir -p build
cd build
cmake .. -DCMAKE_BUILD_TYPE=Release
make
popd

cmake -S deps/SDL -B build -DCMAKE_BUILD_TYPE=Release \
-DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF DSDL_TEST_LIBRARY=OFF

cmake --build build --config Release -j"$(nproc)"

mkdir -p deps/SDL3-CS/native/linux-x64
cp -va build/libSDL3.so* deps/SDL3-CS/native/linux-x64/

pushd deps/SDL3-CS
dotnet publish -c Release -r linux-x64 --self-contained false --output ../../build ./SDL3-CS.Core.sln
popd

pushd src
dotnet publish -c Release -r linux-x64 --output ../build/dreambox/ DreamboxVM.csproj
popd

mkdir -p build/dreambox/content/shaders
for f in src/shaders-src/*.vert src/shaders-src/*.frag
do
  [ -f "$f" ] || continue

  filename=$(basename "$f")
  ext="${filename##*.}"
  base="${filename%.*}"
  out="${SHADE_DIR}/${base}.${ext}.spv"

  echo "Compiling shader: $f -> $out"
  "$SHADE_COMPILER" -V "$f" -o "$out"
done

"$SHADE_COMPILER" -V -S comp src/shaders-src/convert_yuv.glsl -o "${SHADE_DIR}/convert_yuv.spv"
"$SHADE_COMPILER" -V -S comp src/shaders-src/depth_query.glsl -o "${SHADE_DIR}/depth_query.spv"

cp -v build/libSDL3.so build/dreambox/
cp -v src/icon.qoi build/dreambox/
cp -v src/content/bios.wasm src/content/shadowmask.dds build/dreambox/content/
rm -f build/dreambox/DreamboxVM.dbg build/dreambox/SDL3.Core.pdb
