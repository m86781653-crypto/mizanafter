#!/usr/bin/env bash
# Stage pinned OCR assets for the browser test without changing application files.
set -euo pipefail
cd "$(dirname "$0")/../.."
public_dir=node_modules/.mizan-a3-public
assets="$public_dir/mizan-ocr"
mkdir -p "$assets"
cp -R public/. "$public_dir/"
package_dir="$(mktemp -d)"
trap 'rm -r "$package_dir"' EXIT
archive="$(npm pack @tesseract.js-data/eng@1.0.0 --pack-destination "$package_dir" --silent)"
tar -xOf "$package_dir/$archive" package/4.0.0_best_int/eng.traineddata.gz | gzip -dc > "$assets/eng.traineddata"
cp node_modules/tesseract.js/dist/worker.min.js "$assets/"
for core in lstm simd-lstm relaxedsimd-lstm; do
  for extension in wasm wasm.js; do
    cp "node_modules/tesseract.js-core/tesseract-core-$core.$extension" "$assets/"
  done
done
