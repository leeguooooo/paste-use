#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
tool=paste-use
d=$(mktemp -d)
trap 'rm -rf "$d"' EXIT
export HOME="$d" TMPDIR="$d" PATH="$d:$PATH" PASTE_USE_INSTALL_DIR="$d/.local/bin" USE_NO_AUTOUPDATE=1 PASTE_USE_INSTALL_SKILLS=0
mkdir -p "$d/.local/bin"
target="$d/.local/bin/$tool"
printf '#!/bin/sh\necho fixture\n' > "$d/$tool"
tar -czf "$d/pkg" -C "$d" "$tool"
shasum -a 256 "$d/pkg" > "$d/hash"
cat > "$d/curl" <<'SH'
#!/bin/sh
set -eu
case "$2" in
  *.sha256)
    case "$SCENARIO" in
      missing) exit 22 ;;
      duplicate) cat "$HOME/hash" "$HOME/hash" > "$4" ;;
      invalid) echo BAD > "$4" ;;
      *) cp "$HOME/hash" "$4" ;;
    esac ;;
  *) cp "$HOME/pkg" "$4"
     if [ "$SCENARIO" = corrupt ]; then printf x >> "$4"; fi ;;
esac
SH
cat > "$d/shasum" <<'SH'
#!/bin/sh
/usr/bin/shasum "$@" || exit 1
if [ "$SCENARIO" = failed ]; then exit 1; fi
SH
cat > "$d/uname" <<'SH'
#!/bin/sh
case "$1" in -s) echo Darwin ;; -m) echo arm64 ;; esac
SH
chmod +x "$d/curl" "$d/shasum" "$d/uname"
export SCENARIO
SCENARIO=valid
sh install.sh > "$d/log"
cmp "$d/$tool" "$target"
for SCENARIO in corrupt missing invalid duplicate failed; do
  echo existing > "$target"
  if sh install.sh > "$d/log" 2>&1; then echo "accepted $SCENARIO" >&2; exit 1; fi
  test "$(cat "$target")" = existing
done
