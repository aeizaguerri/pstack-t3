#!/usr/bin/env bash
# Three-way merge upstream pstack changes into skills/, from the UPSTREAM pin to a target ref.
# Usage: scripts/sync-upstream.sh [<ref>]   (default: upstream main)
# Leaves conflicts as <<<<<<< port / >>>>>>> upstream markers. Resolve each through T3-NATIVE.md,
# then run `node scripts/check-t3-native.mjs` and bump `sha=` in UPSTREAM.
set -euo pipefail
root=$(git rev-parse --show-toplevel)
cd "$root"
base=$(sed -n 's/^sha=//p' UPSTREAM)
ref=${1:-main}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
git clone --quiet --filter=blob:none --no-checkout https://github.com/cursor/plugins.git "$work/up"
target=$(git -C "$work/up" rev-parse "origin/$ref" 2>/dev/null || git -C "$work/up" rev-parse "$ref")
echo "Syncing ${base:0:7}..${target:0:7}"
git -C "$work/up" diff --name-status --no-renames "$base" "$target" -- pstack/skills cursor-team-kit/skills/deslop |
while IFS=$'\t' read -r status path; do
  case $path in
    pstack/skills/*) dst=skills/${path#pstack/skills/} ;;
    cursor-team-kit/skills/deslop/*) dst=skills/deslop/${path#cursor-team-kit/skills/deslop/} ;;
    *) continue ;;
  esac
  case $status in
    A) mkdir -p "$(dirname "$dst")"; git -C "$work/up" show "$target:$path" > "$dst"; echo "added    $dst" ;;
    D) if [ -e "$dst" ]; then git rm -q -- "$dst"; echo "deleted  $dst"; fi ;;
    M)
      if [ ! -e "$dst" ]; then echo "SKIPPED  $dst (not in this port)"; continue; fi
      git -C "$work/up" show "$base:$path" > "$work/base"
      git -C "$work/up" show "$target:$path" > "$work/theirs"
      if git merge-file -L port -L base -L upstream "$dst" "$work/base" "$work/theirs"; then echo "merged   $dst"; else echo "CONFLICT $dst"; fi ;;
  esac
done
echo "New target sha: $target"
