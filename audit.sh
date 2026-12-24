#!/usr/bin/env bash
# Original diagnosis, server fix, scripts and documentation by OpenAI Codex (GPT-6.3 Astra), working with the server owner.
set -eu
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
[[ $EUID == 0 ]] || { echo "Run from a root shell" >&2; exit 1; }
set +e
dpkg-query -W 'fastpanel*'
apt-cache policy fastpanel2
apt-mark showhold | grep '^fastpanel'
systemctl is-active cron fastpanel2 fastpanel2-nginx
mogwai licence --help 2>&1 | head -30
grep -F 'apps/*.conf' /usr/local/fastpanel2-nginx/settings/fastpanel.conf
cat /etc/cron.d/fastpanel2-updater /etc/apt/sources.list.d/fastpanel2.list
grep -riEn 'fastpanel.*updat|mogwai.*upgrad|repo\.fastpanel\.direct' /etc/cron* /var/spool/cron/crontabs /etc/systemd/system /lib/systemd/system /etc/apt/sources.list* 2>/dev/null
systemctl list-timers --all --no-pager
pgrep -af '/usr/local/fastpanel2/app/updater|apt-get|unattended-upgrade|dpkg'
for x in /usr/local/fastpanel2/{fastpanel,app/updater,app/fastbackup}; do
  echo "$x (embedded references, not proof of traffic)"
  LC_ALL=C grep -aoE 'fp-lic\.fv\.ee|repo\.fastpanel\.direct|/api/(licences|updater)/[a-z_]+' "$x" | sort -u
done
curl -ksS --max-time 45 -o /dev/null -w 'Local license status %{http_code}\n' https://127.0.0.1:8888/license/status
