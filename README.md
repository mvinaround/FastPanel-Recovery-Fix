# FastPanel recovery for Ubuntu 20.04

**What fixed the login?** The browser was waiting for a license check that kept timing out. We added one rule to FastPanel’s own web server (nginx). For requests from the administrator’s IP address or the server itself, nginx now answers `/license/status` locally with the success response the browser expects (HTTP 204). That lets the browser show the normal login screen. You still need your usual credentials.

The rule returns 403 for that check from other addresses. If your IP changes, see step 2 below. We did not edit the FastPanel program or change any passwords. Other parts of FastPanel can still contact the vendor.

**Separately, we froze FastPanel updates** by disabling the nightly job and updater, removing the vendor’s software source from APT and putting the installed FastPanel packages on hold. Ubuntu updates stayed enabled. The freeze also stops future FastPanel security fixes.

**Original diagnosis, server fix, scripts and documentation by OpenAI Codex (GPT-6.3 Astra), working with the server owner.** The owner confirmed a successful login. This is an independent workaround for administrators of their own servers.

## When this helps

The panel showed **License issuance** with untranslated labels even though the websites were running. The installed build was `1.11-ubuntu20.04p121~ols`. Its backend timed out contacting `fp-lic.fv.ee/api/licences/verify` and returned HTTP 451 for `/license/status`. The browser expected 204. A license error alone does not establish a compromise.

The [step-by-step manual](MANUAL.md) includes the commands, rationale, checks and rollback. **The scripts are new wrappers around the live procedure.** Only the original procedure has been exercised on a production server. Other versions, proxies and operating systems need separate review.

## 1. Prepare and diagnose

Use an existing authenticated SSH session. Keep it open and have provider console access. Verify an off-server backup of files and databases and take a snapshot. A copy of a potentially compromised VPS is not a trusted clean backup. If root compromise is suspected, isolate the system and recover from trusted media.

Download the repository to a trusted machine, inspect the scripts, then transfer them to a private directory on the server. Alternatively, from a root shell with Git installed:

```bash
cd /root
git clone https://github.com/mvinaround/FastPanel-Recovery-Fix.git
cd FastPanel-Recovery-Fix
less audit.sh panel.sh updates.sh
bash audit.sh
```

Use Space to scroll and :n to move to the next file in less. Review the audit locally, as cron commands may contain private data. The localhost probe can take 45 seconds and may trigger the existing vendor verification request. Confirm the timeout in the browser Network tab. Do not apply this to an ordinary password error or an unrelated HTTP 451.

## 2. Restore the login screen

Only use a direct IPv4 SSH session from the same address the panel sees for your browser. Check the panel access log and the first field of SSH_CONNECTION. Stop if an intermediary hides client addresses. The rule affects everyone using the shared panel include and denies this status request for other addresses.

```bash
bash panel.sh apply
```

The script adds an exact route in the panel nginx include directory, tests the config and reloads only fastpanel2-nginx. Localhost and your current SSH address receive 204 for this one path. Passwords, sessions and API authentication remain in place. The rule does not isolate the panel from the internet or stop backend connections.

Expect 204 for the status check, 403 for anonymous access to the users API and 200 for the homepage. Hard-refresh the usual HTTPS URL with Ctrl+F5, sign in normally, open a site and check public websites. Use a hostname with a valid certificate. The scripts use curl -k only on loopback without credentials. A 401 at login requires separate account troubleshooting. If your IP changes, undo and reapply from the new direct connection. Do not allow arbitrary addresses.

## 3. Optionally freeze vendor updates

An audit found a daily root updater, an APT repository and references to the licensing host in the updater. Embedded names do not prove traffic. An automatic upgrade could change the login behavior. Freezing also prevents future vendor security fixes. Plan a supported migration or a reviewed upgrade.

Check all jobs and sources listed by the audit. Only proceed with the layout in the manual and no package operations running.

```bash
bash updates.sh freeze
bash updates.sh verify
```

The freeze preserves the other cron tasks, saves originals in /root/fastpanel-freeze-originals, removes execute permissions from the updater, moves the dedicated source out of APT and holds installed fastpanel packages. Ubuntu timers remain enabled. Review the diff and check that no missing holds are printed. Recheck after the next scheduled run. This does not cover custom automation or other vendor services.

## 4. Roll back independently

Review the manual first. Undo only the part you applied. If the freeze stops midway, inspect the saved files and restore only completed steps. Do not delete the backup directory to force a rerun.

```bash
# Restores the original external status check
bash panel.sh undo

# Separately, restores vendor updates, including the scheduled job
bash updates.sh undo
```

The panel script only removes a file bearing its own marker. For an older manual installation, inspect the file and use the manual rollback. Recheck the panel and websites. Remove any temporary access you granted. Never post credentials, cookies or full logs in an issue.
