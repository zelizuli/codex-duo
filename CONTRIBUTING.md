# Contribute to Codex Duo

Thanks for helping Lunar Society make two-account workflows easier to check. A report from a Mac we have not tested is a useful first contribution.

[Report compatibility](https://github.com/zelizuli/codex-duo/issues/new?template=compatibility.yml) · [Good first issues](https://github.com/zelizuli/codex-duo/labels/good%20first%20issue) · [Security](SECURITY.md)

## Three ways to help

1. **Test a version.** Follow [VERIFY.md](VERIFY.md) and record which checks you ran. You can skip sign-in, Chrome or upgrade tests. A second account is optional for build checks.
2. **Test the quick start.** Follow the [installation guide](README.md#install) on a fresh checkout. Tell us where you got stuck and suggest a clearer step.
3. **Fix a specific problem.** For changes involving accounts, application launches or browser control, explain the expected behavior and data boundaries in an issue before writing a large patch.

## Local development

Use a Mac with Swift 6 and the macOS SDK. Opening `Package.swift` in Xcode also works.

```sh
make test
make check
```

Tests use temporary directories. They must never require real accounts, inspect your browsing history or launch a real client. The bundle and link checks need only the SDK. Running the launcher with your real desktop app is an optional manual test.

| File | Responsibility |
| --- | --- |
| [Profile.swift](Sources/CodexDuo/Profile.swift) | Profile ownership, path checks and launch locking |
| [Client.swift](Sources/CodexDuo/Client.swift) | Signed-client discovery, launch and focus |
| [Browser.swift](Sources/CodexDuo/Browser.swift) | Chrome observations and local handoff text |
| [Switcher.swift](Sources/CodexDuo/Switcher.swift) | Native Option panel |
| [Sharing.swift](Sources/CodexDuo/Sharing.swift) | Reviewed, add-only MCP import |
| [DuoApp.swift](Sources/CodexDuo/DuoApp.swift) | App entry point and actions |

Keep the shipping app entirely in Swift using Apple frameworks. Build tools and tests stay outside the bundle. Preserve existing profiles on errors. Do not collect credentials, forward browser traffic, silently change a browser registration, or assume that a process ID proves who controlled a tab.

## Pull requests

Keep changes focused. Include a reproducible example, your test results, what remains untested and how to roll back. Add a regression test for a bug when feasible. Documentation-only contributions may mark build checks as inapplicable. Follow our [code of conduct](CODE_OF_CONDUCT.md). Contributions use the [MIT license](LICENSE).
