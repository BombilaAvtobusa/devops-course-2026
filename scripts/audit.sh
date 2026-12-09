#!/usr/bin/env bash
set -uo pipefail
export LC_ALL=C
pass=0 fail=0
check() {
    local label=$1 expected=$2 actual=$3
    if [[ "$actual" == "$expected" ]]; then
        printf '  [OK]   %s\n' "$label"
        ((pass+=1))
    else
        printf '  [FAIL] %s (expected %s, got %s)\n' "$label" "$expected" "$actual"
        ((fail+=1))
    fi
}
echo "Audit: $(hostname -f), $(date -Is)"
echo '[1] SSH'
effective=$(sudo sshd -T)
field() { awk -v key="$1" '$1==key {print $2}' <<<"$effective"; }
check 'Root login disabled' no "$(field permitrootlogin)"
check 'Password authentication disabled' no "$(field passwordauthentication)"
ssh_port=$(field port)
check 'SSH is configured on a non-default port' 0 "$(test -n "$ssh_port" && test "$ssh_port" != 22; echo $?)"
check 'MaxAuthTries' 3 "$(field maxauthtries)"
echo '[2] Firewall'
firewall=$(sudo ufw status verbose)
check 'UFW active' active "$(awk '/^Status:/{print $2}' <<<"$firewall")"
check 'Default incoming denied' 'deny (incoming),' "$(awk '/^Default:/{print $2,$3}' <<<"$firewall")"
echo '[3] Local accounts'
awk -F: '$3>=1000 && $3<65534 {printf "    %s (uid=%s)\n",$1,$3}' /etc/passwd
printf 'Passed: %s, failed: %s\n' "$pass" "$fail"
test "$fail" -eq 0
