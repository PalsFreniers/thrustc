#!/bin/sh
# Serves the documentation on http://localhost:${PORT:-8000}
cd "$(dirname "$0")" || exit 1
if ! command -v node >/dev/null 2>&1; then
  echo "rundoc: Node.js is required (https://nodejs.org)" >&2
  exit 1
fi
exec node server.js "$@"
