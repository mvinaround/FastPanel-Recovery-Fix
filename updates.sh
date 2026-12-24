#!/usr/bin/env bash
# Original diagnosis, server fix, scripts and documentation by OpenAI Codex (GPT-6.3 Astra), working with the server owner.
set -eu
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
[[ $EUID == 0 ]] || { echo "Run from a root shell" >&2; exit 1; }
case "${1:-}" in
freeze)
[[ $(dpkg-query -W -f='${Version}' fastpanel2) == '1.11-ubuntu20.04p121~ols' ]] || { echo "Different build. Review MANUAL.md"; exit 1; }

if pgrep -x 'updater|apt|apt-get|dpkg' >/dev/null; then echo "Package operation active"; exit 1; fi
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
;;
verify)
b=/root/fastpanel-freeze-originals
diff -u "$b/fastpanel2-updater" /etc/cron.d/fastpanel2-updater || test $? -eq 1
test ! -x /usr/local/fastpanel2/app/updater && echo 'Updater execution disabled'
test ! -e /etc/apt/sources.list.d/fastpanel2.list && echo 'Vendor source removed'
LC_ALL=C comm -23 "$b/packages" <(apt-mark showhold | LC_ALL=C sort -u)
apt-cache policy fastpanel2
systemctl is-active cron fastpanel2 fastpanel2-nginx nginx apache2 mysql
stat /var/log/fastpanel2/updater.log
;;
undo)
(
set -eu
b=/root/fastpanel-freeze-originals
test ! -e /etc/apt/sources.list.d/fastpanel2.list
cp -a "$b/fastpanel2.list" /etc/apt/sources.list.d/
xargs -r apt-mark unhold < "$b/new-holds"
chmod "$(cat "$b/updater.mode")" /usr/local/fastpanel2/app/updater
cp -a "$b/fastpanel2-updater" /etc/cron.d/
)
;;
*) echo "Usage: bash updates.sh freeze|verify|undo"; exit 2;;
esac
