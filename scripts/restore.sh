#!/usr/bin/env bash
set -Eeuo pipefail
if (( $# != 2 )); then
  echo "Usage: $0 world-YYYYMMDD-HHMM.tar.gz EMPTY_DESTINATION" >&2; exit 2
fi
name="$1"; dest="$2"
[[ "$name" =~ ^world-[0-9]{8}-[0-9]{4}\.tar\.gz$ ]] || { echo 'Invalid backup name' >&2; exit 2; }
[[ -d "$dest" && -z "$(ls -A -- "$dest")" ]] || { echo 'Destination must be an existing empty directory' >&2; exit 2; }
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
aws s3 cp "s3://${BACKUP_BUCKET:-mc-world-backup-24110291}/backups/$name" "$tmp/$name" --region "${AWS_REGION:-us-east-1}" --only-show-errors
python3 - "$tmp/$name" "$dest" <<'PY'
import pathlib, sys, tarfile
archive, destination = sys.argv[1:]
root = pathlib.Path(destination).resolve()
with tarfile.open(archive, 'r:gz') as tar:
    for member in tar.getmembers():
        target = (root / member.name).resolve()
        if not target.is_relative_to(root) or not (member.isfile() or member.isdir()):
            raise SystemExit(f'Unsafe archive member: {member.name}')
    tar.extractall(root, filter='data')
if not list(root.glob('*/level.dat')):
    raise SystemExit('Archive has no world level.dat')
print(f'Restored to {root}; live server was not changed')
PY
