#!/bin/zsh
# builds the project and makes install/Refract.app, a standalone app without references to Homebrew
cd ${0:a:h}; export JAVA_HOME=/opt/homebrew/opt/openjdk@17
[[ -f build/build.ninja ]] || cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=RelWithDebInfo -DCMAKE_OSX_DEPLOYMENT_TARGET=27.0 '-DCMAKE_PREFIX_PATH=/opt/homebrew;/opt/homebrew/opt/libarchive;/opt/homebrew/opt/qtbase' -DENABLE_LTO=OFF || exit 1
# one compiler per 2 GB of memory, more than that makes the Mac swap
ninja -C build -j$(($(sysctl -n hw.memsize) / 2147483648)) || exit 1
rm -rf install/Refract.app
cmake --install build --prefix install > build/install.log 2>&1
A=install/Refract.app; C=$A/Contents; F=$C/Frameworks
chmod -R u+w $A; xattr -cr $A
for l in $C/MacOS/*.dylib; do [[ -e $F/${l:t} ]] && rm $l || mv $l $F/; done
machos=($C/MacOS/refract $C/PlugIns/*/*.dylib $F/*.dylib(.) $F/Qt*.framework/Versions/A/Qt*(.))
for f in $machos; do
  args=()
  for ref in $(otool -L $f | awk 'NR>1 && /\/opt\/homebrew/ {print $1}' | sort -u); do
    [[ $ref == *.framework/* ]] && t=${ref##*/lib/} || t=${ref:t}
    [[ -e $F/$t ]] || { cp -L $ref $F/$t && chmod u+w $F/$t && echo "added $t"; missing=1; }
    args+=(-change $ref @executable_path/../Frameworks/$t)
  done
  id=$(otool -D $f | sed -n 2p); [[ $id == /opt/homebrew* ]] && { [[ $id == *.framework/* ]] && t=${id##*/lib/} || t=${id:t}; args+=(-id @executable_path/../Frameworks/$t) }
  (( $#args )) && install_name_tool $args $f 2>&1 | grep -v "invalidate the code signature"
done
codesign --sign - --deep --force --entitlements program_info/App.entitlements $A 2>&1 | grep -v replacing
codesign --verify --deep --strict $A && echo "signature ok"
[[ -n $missing ]] && echo "libraries were added, their own references need checking"
for f in $C/MacOS/refract $C/PlugIns/*/*.dylib $F/*.dylib $F/Qt*.framework/Versions/A/Qt*(.); do otool -L $f | grep -q homebrew && echo "still references Homebrew: $f"; done; true
