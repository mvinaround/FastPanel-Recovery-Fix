# FASTPANEL 1.11 recovery notes

Tested on Ubuntu 20.04.6, fastpanel2 1.11-ubuntu20.04p121~ols. This is a panel web interface workaround only. The backend is unchanged and may still contact external services. It does not repair vulnerabilities or verify that a server is clean.

Original diagnosis, server fix, scripts and documentation by OpenAI Codex (GPT-6.3 Astra), working with the server owner.

## Results

Before the change, GET /license/status returned 451 because the vendor verification request timed out. The installed web client expected 204. After the change the local and remote status checks returned 204, the panel homepage returned 200 and anonymous /api/users still returned 403. The panel access log subsequently showed HTTP 200 on /login and an authenticated site detail request. No password change was required.

## Instructions for another administrator or GPT

Use only on an authorized server. Keep an existing SSH session open. Record the package version with dpkg-query -W fastpanel2. Confirm the same symptoms and client behavior. Check that the panel on 8888 uses the same nginx binary, service and server-level apps/*.conf include. Inspect other vhosts using that include. Stop if these differ or if a reverse proxy makes multiple users appear to have the same IP.

This example assumes a direct IPv4 SSH connection from the same public IP as the browser. Verify that against the panel access log before proceeding. Other IPs get 403 for this specific status URL, including other legitimate panel administrators. This does not restrict access to the rest of the panel. A changed client IP requires editing the address and testing and reloading again.

Keep a provider snapshot or verified backup. The new file must be absent. Existing files are left intact. Run in a separate Bash subshell as root. The exit trap removes the new file if testing fails.

```bash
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
```

Verify from the administrator's browser using a hard refresh. Sign in normally and check the site list. If it fails, record the request path and HTTP status without cookies or credentials. Do not override login, API or session checks. Confirm the websites still respond. Check after any panel configuration regeneration.

## Rollback

Only if the file was created by this procedure, run as root.

```bash
rm -- /usr/local/fastpanel2-nginx/apps/local-status.conf &&
/usr/local/sbin/fastpanel2-nginx -t &&
systemctl reload fastpanel2-nginx
```

The original external status check will resume. Revoke temporary SSH access after verification.

## Disable FastPanel automatic updates

**Applied and verified on 24 December 2026 at 04:46 UTC.** The daily updater was disabled, its executable permissions removed, the vendor source removed from active APT configuration and all eight installed FastPanel packages held. Only the updater cron line changed. The panel status returned 204, the main site returned 200 and both Ubuntu APT timers remained active. The next scheduled run has not yet passed. Rollback is documented but untested. It does not block all outbound traffic or protect against existing compromise. Frozen packages also miss vendor security fixes.

### Check each server first

Run as root in Bash. Check for extra update jobs, package sources and running updates. Do not proceed during an update. Confirm that the source file below contains only FastPanel entries and that the updater is a regular file. Adapt the procedure if paths or jobs differ. Keep a verified backup.

```bash
cat /etc/cron.d/fastpanel2-updater /etc/apt/sources.list.d/fastpanel2.list
grep -riEn 'fastpanel.*updat|mogwai.*upgrad|repo\.fastpanel\.direct' /etc/cron* /var/spool/cron/crontabs /etc/systemd/system /lib/systemd/system /etc/apt/sources.list* 2>/dev/null
systemctl list-timers --all --no-pager
pgrep -af '/usr/local/fastpanel2/app/updater|apt-get|unattended-upgrade|dpkg'
```

### Apply once

The audited updater runs daily at 00:35 UTC. Its cron file also runs database sync, statistics and Cloudflare IP maintenance. Preserve those lines. Leave Ubuntu sources and APT timers alone. The following saves originals, comments out only the updater job, removes execute permissions from the updater, moves the vendor source outside APT and holds installed FastPanel packages. If a command fails, inspect the partial changes before continuing.

```bash
(
set -euo pipefail
umask 077
b=/root/fastpanel-freeze-originals
c=/etc/cron.d/fastpanel2-updater
s=/etc/apt/sources.list.d/fastpanel2.list
u=/usr/local/fastpanel2/app/updater
for f in "$c" "$s" "$u"; do test -f "$f" && test ! -L "$f" || exit 1; done
grep -Eq '^[[:space:]]*[^#[:space:]].*root[[:space:]]+/usr/local/fastpanel2/app/updater([[:space:]]|$)' "$c"
grep -q 'repo\.fastpanel\.direct' "$s"
test "$(grep -Ec '^[[:space:]]*[^#[:space:]]' "$s")" = 1
grep -Eq '^deb (\[arch=amd64\] )?https?://repo\.fastpanel\.direct/? focal main[[:space:]]*$' "$s"
mkdir -m 700 "$b"
cp -a "$c" "$s" "$b/"
stat -c %a "$u" > "$b/updater.mode"
dpkg-query -W -f='${db:Status-Status} ${binary:Package}\n' 'fastpanel*' | awk '$1=="installed"{print $2}' | LC_ALL=C sort -u > "$b/packages"
test -s "$b/packages"
apt-mark showhold | LC_ALL=C sort -u > "$b/previous-holds"
LC_ALL=C comm -23 "$b/packages" "$b/previous-holds" > "$b/new-holds"
sed -Ei '\@^[[:space:]]*[^#[:space:]].*root[[:space:]]+/usr/local/fastpanel2/app/updater([[:space:]]|$)@s/^/# frozen /' "$c"
grep -q '^# frozen .*app/updater' "$c"
chmod a-x "$u"
mv "$s" "$b/disabled.list"
xargs -r apt-mark hold < "$b/new-holds"
)
```

### Verify

Confirm the only cron change is the commented updater line. The missing-holds check should print nothing. Check for other active vendor sources and timers, verify the login and sites, and review the updater log after the next scheduled run. Do not run the updater as a test.

```bash
b=/root/fastpanel-freeze-originals
diff -u "$b/fastpanel2-updater" /etc/cron.d/fastpanel2-updater
test ! -x /usr/local/fastpanel2/app/updater && echo 'Updater execution disabled'
test ! -e /etc/apt/sources.list.d/fastpanel2.list && echo 'Vendor source removed'
LC_ALL=C comm -23 "$b/packages" <(apt-mark showhold | LC_ALL=C sort -u)
apt-cache policy fastpanel2
systemctl is-active cron fastpanel2 fastpanel2-nginx nginx apache2 mysql
stat /var/log/fastpanel2/updater.log
```

### Undo the update freeze only

This re-enables vendor updates. Review any intervening edits first. Restore only the steps that were applied. Existing package holds remain in place. The login workaround is separate.

```bash
(
set -eu
b=/root/fastpanel-freeze-originals
test ! -e /etc/apt/sources.list.d/fastpanel2.list
cp -a "$b/fastpanel2.list" /etc/apt/sources.list.d/
xargs -r apt-mark unhold < "$b/new-holds"
chmod "$(cat "$b/updater.mode")" /usr/local/fastpanel2/app/updater
cp -a "$b/fastpanel2-updater" /etc/cron.d/
)
```
