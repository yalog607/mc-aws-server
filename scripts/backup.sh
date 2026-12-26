#!/usr/bin/env bash
set -Eeuo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "$0")" && pwd)"
BACKUP_LOG="${BACKUP_LOG:-/var/log/minecraft-ops/backup.log}"
exec >>"$BACKUP_LOG" 2>&1
MC_DIR="${MC_DIR:-/opt/minecraft}"
BUCKET="${BACKUP_BUCKET:-mc-world-backup-24110291}"
REGION="${AWS_REGION:-us-east-1}"
exec 9> /tmp/minecraft-backup.lock
flock -n 9 || { echo 'Backup already running' >&2; exit 1; }
TMP_DIR="$(mktemp -d)"
save_disabled=0
cleanup() {
  local status=$?
  trap - EXIT
  if (( save_disabled )); then
    if ! python3 "$SCRIPT_DIR/minecraft_rcon.py" save-on; then
      echo 'ERROR: could not restore automatic saving; intervene immediately' >&2
      status=1
    fi
  fi
  rm -rf -- "$TMP_DIR"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 1' INT TERM
cd "$MC_DIR"
mapfile -t worlds < <(find . -mindepth 2 -maxdepth 2 -name level.dat -type f -printf '%h\n' | sort)
(( ${#worlds[@]} > 0 )) || { echo 'No world directories found' >&2; exit 1; }
name="world-$(date -u +%Y%m%d-%H%M).tar.gz"
key="backups/$name"
# Refuse an existing key; head-object failures other than 404 must not be treated as absence.
if aws s3 ls "s3://$BUCKET/$key" --region "$REGION" | grep -q .; then
  echo 'Backup already exists for this minute' >&2; exit 1
fi
save_disabled=1
python3 "$SCRIPT_DIR/minecraft_rcon.py" save-off
python3 "$SCRIPT_DIR/minecraft_rcon.py" 'save-all flush'
tar -czf "$TMP_DIR/$name" -- "${worlds[@]}"
python3 "$SCRIPT_DIR/minecraft_rcon.py" save-on
save_disabled=0
tar -tzf "$TMP_DIR/$name" >/dev/null
aws s3 cp "$TMP_DIR/$name" "s3://$BUCKET/$key" --region "$REGION" --only-show-errors
echo "Backup completed: s3://$BUCKET/$key"
