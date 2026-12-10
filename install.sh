#!/bin/sh
# Builds the compiler and puts the standard library next to it, in build/lib.
# With a prefix, such as ~/.local, also installs <prefix>/bin/thrust and <prefix>/lib/thrust.
set -e
cd "$(dirname "$0")"
c3c build
rm -rf build/lib
cp -r lib build/lib
if [ -n "$1" ]; then
	mkdir -p "$1/bin" "$1/lib/thrust"
	cp build/thrust "$1/bin/thrust"
	cp -r lib/. "$1/lib/thrust/"
fi
