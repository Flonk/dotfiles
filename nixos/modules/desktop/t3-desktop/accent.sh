v="${1:-}"
if [ -z "$v" ]; then
  qs ipc call accent get
  exit $?
fi
out=$(qs ipc call accent set "$v" 2>&1) || {
  echo "quickshell is not answering: $out" >&2
  exit 1
}
if [ "$out" = invalid ]; then
  echo "usage: t3os settings accent [#rrggbb|reset]" >&2
  exit 2
fi
printf '%s\n' "$out"
