#!/bin/bash
# Builds the Todo example's process and packs it with its pages into a .na:
#   Examples/Todo/build.sh [--debug]
set -euo pipefail

example="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
kit_root="$(cd "$example/../.." && pwd)"
debug=()
[[ "${1:-}" == "--debug" ]] && debug=(--debug)

mkdir -p "$example/bin"
if ((${#debug[@]})); then
    (cd "$example/process" && go build -o "$example/bin/todo" .)
else
    (cd "$example/process" && GOARCH=arm64 go build -o "$example/bin/todo-arm64" . \
        && GOARCH=amd64 go build -o "$example/bin/todo-amd64" .)
    lipo -create -output "$example/bin/todo" "$example/bin/todo-arm64" "$example/bin/todo-amd64"
    rm "$example/bin/todo-arm64" "$example/bin/todo-amd64"
fi

staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
rsync -a --exclude process --exclude pages --exclude build.sh --exclude '.*' "$example/" "$staging/"
"$kit_root/scripts/package-na.sh" --plugin "$staging" --output "$kit_root/.build/na" \
    --pages-package "$kit_root" --pages-product NoraTodoPages --principal-class NoraTodoPages.TodoPages \
    ${debug[@]+"${debug[@]}"}
