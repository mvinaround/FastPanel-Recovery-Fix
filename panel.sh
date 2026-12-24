#!/usr/bin/env bash
# Original diagnosis, server fix, scripts and documentation by OpenAI Codex (GPT-6.3 Astra), working with the server owner.
set -eu
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
[[ $EUID == 0 ]] || { echo "Run from a root shell" >&2; exit 1; }
case "${1:-}" in
apply)
[[ $(dpkg-query -W -f='${Version}' fastpanel2) == '1.11-ubuntu20.04p121~ols' ]] || { echo "Different build. Review MANUAL.md"; exit 1; }

grep -Fq 'include /usr/local/fastpanel2-nginx/apps/*.conf;' /usr/local/fastpanel2-nginx/settings/fastpanel.conf
[[ $(curl -ksS --max-time 45 -o /dev/null -w '%{http_code}' https://127.0.0.1:8888/license/status) == 451 ]] || { echo "Expected HTTP 451. Stop and diagnose."; exit 1; }
(
set -eu
cd /usr/local/fastpanel2-nginx/apps
f=local-status.conf
test ! -e "$f" && test ! -L "$f" || exit 1
addr=${SSH_CONNECTION%% *}
python3 -c 'import ipaddress,sys; ipaddress.IPv4Address(sys.argv[1])' "$addr"
case "$addr" in ''|*[!0-9.]*) exit 1;; esac
trap 'rm -f "$f"; /usr/local/sbin/fastpanel2-nginx -t && systemctl reload fastpanel2-nginx' EXIT
# fastpanel-recovery managed file
cat > "$f" <<EOF
# fastpanel-recovery managed file
location = /license/status {
    add_header Cache-Control "no-store" always;
    if (\$remote_addr = 127.0.0.1) { return 204; }
    if (\$remote_addr = $addr) { return 204; }
    return 403;
}
EOF
/usr/local/sbin/fastpanel2-nginx -t
systemctl reload fastpanel2-nginx
sleep 1
for path in /license/status /api/users /; do
code=$(curl -ksS --max-time 4 -o /dev/null -w '%{http_code}' "https://127.0.0.1:8888$path")
echo "$path $code"
case "$path:$code" in /license/status:204|/api/users:403|/:200) ;; *) exit 1;; esac
done
trap - EXIT
)
;;
undo)
grep -Fxq '# fastpanel-recovery managed file' /usr/local/fastpanel2-nginx/apps/local-status.conf
rm -- /usr/local/fastpanel2-nginx/apps/local-status.conf &&
/usr/local/sbin/fastpanel2-nginx -t &&
systemctl reload fastpanel2-nginx
;;
*) echo "Usage: bash panel.sh apply|undo"; exit 2;;
esac
