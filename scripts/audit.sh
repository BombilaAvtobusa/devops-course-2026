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

echo '[4] Web server'
check 'Nginx active' active "$(systemctl is-active nginx)"
check 'Nginx configuration syntax' 0 "$(sudo nginx -t >/dev/null 2>&1; echo $?)"
check 'TLS certificate validity threshold' 0 "$(openssl x509 -checkend "${MIN_CERT_SECONDS:-2592000}" -noout -in /etc/ssl/certs/devops.crt >/dev/null 2>&1; echo $?)"
world_writable=$(find /var/www/devops-site -perm -o+w)
key_mode=$(sudo stat -c '%a' /etc/ssl/private/devops.key)
check 'No world-writable resources and TLS key mode 600' ':600' "$world_writable:$key_mode"


echo '[5] Containers'
check 'Docker active' active "$(systemctl is-active docker)"
check 'PostgreSQL container ready' healthy "$(docker inspect -f '{{.State.Health.Status}}' app-db-1)"
listeners=$(ss -H -tln | awk '$4 ~ /:(5000|5432)$/ && $4 !~ /^127[.]0[.]0[.]1:/ {print $4}')
check 'No external listeners on 5000 or 5432' '' "$listeners"
check 'Mode of application .env' 600 "$(stat -c '%a' ~/app/.env)"

printf 'Passed: %s, failed: %s\n' "$pass" "$fail"
test "$fail" -eq 0
