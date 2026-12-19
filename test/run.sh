#!/bin/sh
# Run the test suite. Usage: test/run.sh [path/to/vim-or-nvim]
set -eu
cd "$(dirname "$0")/.."

editor=${1:-vim}
case "$(basename "$editor")" in
  nvim*) exec "$editor" --headless -u NONE -i NONE -n -S test/runner.vim ;;
  *)     exec "$editor" -N -u NONE -i NONE -n -es -S test/runner.vim ;;
esac
