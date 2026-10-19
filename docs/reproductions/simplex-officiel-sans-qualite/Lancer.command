#!/bin/zsh
set -eu
reproduction_directory=${0:A:h}
reproduction_root=$(git -C "$reproduction_directory" rev-parse --show-toplevel)
reproduction_instance="$reproduction_root/.git/quality-validation/reproduction-simplex-officiel-2026-10-18"
reproduction_save="$reproduction_instance/user-data/saves/simplex-officiel-demonstration.zip"
if [[ ! -f "$reproduction_save" ]]; then
  print -u2 'La sauvegarde de démonstration est absente de cette copie du dépôt.'
  exit 1
fi
exec /usr/bin/open -n -a '/Users/francoisdevemy/Applications/Factorio 2.1/underlying 2.1.app' --args \
  --config "$reproduction_instance/config.ini" \
  --mod-directory "$reproduction_instance/mods" \
  --window-size 1920x1080 \
  --disable-audio \
  --load-game "$reproduction_save"
