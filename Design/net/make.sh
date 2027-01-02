#!/bin/sh
# الصفحة في ملف واحد:  sh make.sh
cd "$(dirname "$0")" && NODE_PATH=${NODE_PATH:-/home/claude/bahn/node_modules} /home/claude/bahn/node_modules/.bin/esbuild app.js --bundle --minify --loader:.webp=dataurl --loader:.ttf=dataurl --format=iife --target=safari17 --outfile=../../Resources/Net/net.js && sed 's#<script src="net.js">#<script defer src="net.js">#' net.html > ../../Resources/Net/net.html && cp gown.css ../../Resources/Net/gown.css && ls -la ../../Resources/Net
