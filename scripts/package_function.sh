#!/usr/bin/env bash
# Build build/function.zip: the handler, its production dependencies and the
# Azure Functions configuration.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
stage="$(mktemp -d)"
mkdir -p build "$stage/handler"
cp -R infra/function/. "$stage/"
cp -R handler/src "$stage/handler/src"
cp package.json package-lock.json "$stage/"
(cd "$stage" && npm ci --omit=dev --no-audit --no-fund --loglevel=error)
# Only the package is replaced; the staging folder is left to the system's cleanup.
(cd "$stage" && zip -qr function.zip host.json package.json eventgrid handler node_modules)
mv -f "$stage/function.zip" build/function.zip
echo "build/function.zip"
