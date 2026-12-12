#!/usr/bin/env bash
# Разбор потоков — чистый JS без Qt, поэтому проверяется node напрямую,
# а не через QML. Это на два порядка быстрее и не требует ни агента, ни экрана.
set -u
cd "$(dirname "$0")/.."
rc=0
for t in tests/js/*.test.mjs; do
    [ -e "$t" ] || continue
    if node "$t"; then :; else rc=1; echo "ПРОВАЛ: $t" >&2; fi
done
exit $rc
