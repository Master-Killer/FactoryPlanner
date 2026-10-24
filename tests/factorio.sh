#!/bin/bash
set -e

# Factorio locks its write-data directory, so give each worktree one of its own. Pass
# --instance to print it; a --dump-data lands in its script-output
FACTORIO=${FACTORIO:-/opt/factorio/bin/x64/factorio}
GIT="git -C $(dirname $0)"
INSTANCES=$($GIT rev-parse --path-format=absolute --git-common-dir)/factorio-instances
INSTANCE=$INSTANCES/$(basename $($GIT rev-parse --show-toplevel))
CONFIG=$INSTANCE/config/config.ini

[ "$1" = "--instance" ] && { echo $INSTANCE; exit 0; }

# Instances whose worktree is gone, so that removing one is all the teardown there is
WORKTREES=$($GIT worktree list --porcelain | sed -n 's|^worktree .*/||p')
for dir in $INSTANCES/*/; do
  [ -d "$dir" ] || continue
  printf '%s\n' "$WORKTREES" | grep -qxF "$(basename $dir)" || rm -rf "$dir"
done

# Written fresh on every launch, so the instance follows the real config, and so
# no instance keeps an outdated one around
mkdir -p $INSTANCE/config
USERDATA=${FACTORIO_USERDATA:-$HOME/Library/Application Support/factorio}
if [ -f "$USERDATA/config/config.ini" ]; then
  cp "$USERDATA/player-data.json" $INSTANCE/
  sed "s|^write-data=.*|write-data=$INSTANCE|" "$USERDATA/config/config.ini" > $CONFIG
else
  # Passing -c makes the game default read-data to the distro path (/usr/share),
  # so spell out the executable-relative path it would deduce without a config
  READ_DATA=__PATH__executable__/../../data
  if [ -d "$(dirname "$FACTORIO")/../data/core" ]; then
    READ_DATA=__PATH__executable__/../data
  fi
  printf '[path]\nread-data=%s\nwrite-data=%s\n' "$READ_DATA" "$INSTANCE" > "$CONFIG"
fi

# Keep native achievement notifications out of GUI captures in this isolated instance.
if [ "${FP_TEST_GRAPHICS:-0}" = "1" ]; then
  awk '
    /^[[:space:];]*hide-achievement-popups=/ { next }
    /^\[other\]$/ { found=1; print; print "hide-achievement-popups=true"; next }
    { print }
    END { if (!found) print "[other]\nhide-achievement-popups=true" }
  ' "$CONFIG" > "$CONFIG.graphics"
  mv "$CONFIG.graphics" "$CONFIG"
fi

if [ "${FACTORIO_GUI_LAUNCH:-0}" = "1" ]; then
  FACTORIO_APP=${FACTORIO%/Contents/MacOS/factorio}
  exec /usr/bin/open -W -n -a "$FACTORIO_APP" --args -c "$CONFIG" --disable-audio "$@"
fi
exec "$FACTORIO" -c "$CONFIG" --disable-audio "$@"
