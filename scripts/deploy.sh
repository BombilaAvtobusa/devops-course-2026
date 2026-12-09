#!/usr/bin/env bash
set -euo pipefail

root=$(git rev-parse --show-toplevel)
root=$(cd "$root" && pwd -P)
remote_dir=/var/www/devops-site
url=https://devops.local/
cert=${DEVOPS_CA_CERT:-"$HOME/devops.crt"}
ssh_cmd=${DEVOPS_RSYNC_SSH:-"ssh -o BatchMode=yes -o ConnectTimeout=5"}
args=(-avzi --delete --chmod=D755,F644)
case "$#:${1-}" in
    0:) ;;
    1:--dry-run) args+=(--dry-run) ;;
    *) printf 'Usage: %s [--dry-run]\n' "$0" >&2; exit 1 ;;
esac
if [[ ! -f "$root/site/index.html" ]]; then
    echo 'Missing site/index.html' >&2
    exit 1
fi
if [[ -n $(git -C "$root" status --porcelain --untracked-files=normal) ]]; then
    echo 'The repository has uncommitted changes' >&2
    exit 1
fi
rsync "${args[@]}" -e "$ssh_cmd" "$root/site/" "devops:$remote_dir/" || exit 1
if [[ ${1-} == --dry-run ]]; then
    exit 0
fi
curl_args=(-fsS --noproxy '*' --max-time 8 --cacert "$cert")
if [[ -n ${DEVOPS_SITE_ADDRESS-} ]]; then
    curl_args+=(--resolve "devops.local:443:$DEVOPS_SITE_ADDRESS")
fi
curl "${curl_args[@]}" -o /dev/null "$url" || exit 1
printf 'Deployed %s\n' "$(git -C "$root" rev-parse --short HEAD)"
