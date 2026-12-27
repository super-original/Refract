#!/bin/zsh
# makes the other icon files from Refract.icon, needs Xcode and ImageMagick
set -e
cd ${0:a:h}
ictool="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
tmp=$(mktemp -d)
"$ictool" Refract.icon --export-image --output-file $tmp/full.png --platform macOS --rendition Default --width 1024 --height 1024 --scale 1 >/dev/null
magick $tmp/full.png -resize 256x256 com.superoriginal.Refract_256.png
magick $tmp/full.png -define icon:auto-resize=256,128,64,48,32,24,16 refract.ico

# .icns files need the margin around the icon that macOS adds to .icon files by itself
magick $tmp/full.png -resize 824x824 -background none -gravity center -extent 1024x1024 $tmp/padded.png
mkdir $tmp/refract.iconset
for size in 16 32 128 256 512; do
    magick $tmp/padded.png -resize ${size}x$size $tmp/refract.iconset/icon_${size}x$size.png
    magick $tmp/padded.png -resize $((size * 2))x$((size * 2)) $tmp/refract.iconset/icon_${size}x$size@2x.png
done
iconutil -c icns -o refract.icns $tmp/refract.iconset

cp com.superoriginal.Refract.svg ../launcher/resources/multimc/scalable/launcher.svg
