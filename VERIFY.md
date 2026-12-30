# Verification checklist · 验收指南

Record the macOS and client versions with each run. A check on one release does not establish compatibility with later versions. Never attach a profile, account identifier, screenshot of private data or raw environment dump to an issue.

## Build

Run `make test` and `make check` in a clean checkout. Inspect `swift package describe`, the build steps in `Makefile`, the installed bundle, the `otool -L` output and `.build/imports.txt`. There should be a Swift executable, Info.plist, a generated icon and the code signature. The icon generator and tests stay outside the app.

## Desktop checks

| Check | Expected result |
| --- | --- |
| Open and repeat | With A open, launch Codex 2 twice. There are two official main processes. The second launch reuses B's PID. |
| Login | Confirm two distinct accounts and workspaces in the official windows. Do not send credentials to anyone. |
| Local state | Trace the parents of both official app servers. Verify their open state databases are distinct, including the file IDs. |
| Parallel work | Ask each window for a different harmless calculation without tools. Check both answers and verify that neither task was interrupted. |
| Persistence | After B finishes all work, quit only B normally. Reopen it and verify that B kept its identity, A retained its PID and both databases still differ. |
| Tools | Check public skills in each profile. Use synthetic inputs for imports. A private service must stay private. Verify connected accounts separately with each provider's read-only identity check. |
| Browser | Check `--status` before login, after login and again after a delay. The registered Chrome host may move repeatedly. Stop sensitive browser work if routing is uncertain. |
| Upgrade | When a real update is available, quit B, update through A and repeat the desktop checks. Confirm both running versions. |
| Rollback | Move the launcher and optional allowlist aside. Preserve both profiles. Test [restore](SHARING.md) with synthetic settings before using private backups. |

### Local inspection on macOS

These commands show process identities and file paths. Review locally and redact home paths before sharing. Multiple helper processes are normal.

```sh
"$HOME/Applications/Codex 2.app/Contents/MacOS/CodexDuo" --status
ps -A -o pid,ppid,comm | grep -E '/MacOS/(ChatGPT|Codex|codex)$|Codex \(Aperitif\)$'
lsof -nP -a -c codex -Fn | awk '/^p/{p=$0} /\/state_[0-9]+\.sqlite$/ {print p,$0}' | sort -u
stat -f '%d %i %N' "$HOME"/.codex/state_*.sqlite "$HOME"/.codex-b/home/state_*.sqlite
```

## Initial local observations

On macOS 27.2.1, Apple Silicon, with ChatGPT 26.1218.102019, two official processes stayed open. Repeating a launch reused the second process. The user confirmed the second account and workspace. The two client process trees held different `state_5.sqlite` files. After a normal quit and relaunch of B, the primary PID stayed unchanged, B reused its own database and the official CLI reported ChatGPT login for both profiles.

After relaunch, two read-only `account/read` requests with token refresh disabled returned distinct signed-in ChatGPT identities. The comparison was local and only the count and match result were reported. This was an acceptance check outside the launcher.

Two temporary official app-server processes concurrently ran `skills/list` under the respective profile homes. Both saw the common skills. A separate synthetic import was read back by the official CLI. Both test profiles saw the shared entry and retained only their respective private entries. These checks did not exercise simultaneous model turns or third-party OAuth identities.

**The standard Chrome manifest switched between profiles during the test.** After the second client restarted, the manifest pointed to the second profile, then the primary, then the second again. After using **Show Primary**, six browser manifests matched their original checksums. A switch of focus does not guarantee routing. No live browser command was sent and the launcher did not edit the registration. A real client update was not attempted.

## 中文验收要点

- 记录客户端版本。主实例运行时连续打开两次 Codex 2，确认第二实例进程号不变。根据父子进程和实际打开的数据库路径确认隔离。
- 在官方窗口分别核对身份和工作区。两边同时运行不同的只读任务。B 任务结束后正常退出并重开，检查 A 会话、B 登录和原数据库。
- 通过模拟配置测试白名单、拒绝敏感项、备份和回退。实际第三方授权按服务单独核对。
- 登录和重开后多次检查 Chrome 注册归属。实测出现主、次实例间切换，不能据一次检查认定后续请求一定由某个账号接收。
- 真实升级后复测。请勿为验收强制重启、升级、退出主账号或删除账号目录。
