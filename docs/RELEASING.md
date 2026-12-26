# Releasing Racelore

## Cutting a Release

1. Ensure `project.godot`, `export_presets.cfg`, `packaging/linux/control`, and `packaging/windows/racelore.nsi` agree on the version:
   ```bash
   ./tools/version.sh --check
   ```
   To bump to a new version (for example `0.0.2`, build code `2`):
   ```bash
   ./tools/version.sh --set 0.0.2 2
   ```
2. Run local verification before tagging:
   ```bash
   ./tools/ci_dry_run.sh
   ```
3. Run the **Release** workflow manually first to verify all builds before publishing:
   - Open the **Actions** tab on GitHub -> select **Release** -> click **Run workflow** -> keep **Dry run** checked (`true`) -> run it.
   - Download the uploaded workflow artifacts (`linux-deb`, `windows-setup`, `android-apk`, `ios-ipa`, and `macos-dmg` if present) and inspect them.
4. Only after the dry run succeeds, create and push the release tag:
   ```bash
   git tag v0.0.1
   git push origin v0.0.1
   ```
   Pushing a `v*` tag triggers `.github/workflows/release.yml` and publishes a GitHub Pre-Release using `docs/release/v0.0.1.md`.

## Dry Run & Single-Platform Re-Runs

In GitHub Actions, run the **Release** workflow manually (`workflow_dispatch`):

- **`dry_run`** (default `true`): builds and uploads workflow artifacts only; skips the `release` publish job.
- **`run_checks`** (default `false`): runs `tools/check_release.gd` on each enabled runner (never runs on tag pushes).
- **`linux` / `windows` / `android` / `ios` / `macos`** (all default `true`): toggle individual platforms on or off to re-test a single target without paying for unrelated runners.

## App Icons

Platform icons live under `assets/icon/` (`icon_1024.png`, `icon_512.png`, `icon_256.png`, `android_192.png`, `android_foreground_432.png`, `android_background_432.png`, and `racelore.ico`) and are generated from `docs/logo.png` via:

```bash
./tools/make_icons.sh
```

Both `packaging/linux/build_deb.sh` and `packaging/windows/racelore.nsi` fail immediately if their required icon files are missing.

## If a Release Failed (Delete and Re-push a Tag)

If you need to fix something after tagging and re-run the release from scratch:

```bash
git tag -d v0.0.1
git push --delete origin v0.0.1
# Make fixes, commit, and push main, then retag:
git tag v0.0.1
git push origin v0.0.1
```

## Re-running a Failed Job

Open the failed workflow run in the **Actions** tab and click **Re-run failed jobs** (top right of the run page). GitHub re-runs only the failed jobs and any downstream jobs that depend on them (such as `release`), and `gh release upload --clobber` safely replaces existing assets on a tag release. Every job also uploads `*-logs` artifacts (`if: always()`) and prints the last 150 lines of failed logs directly in the job output.

## Runner Cost Note (Private Repositories)

`build-apple` (which builds both iOS and optional macOS on a single runner) runs on `macos-15` by default (configurable via repository variable `APPLE_RUNNER` or in `build-apple`'s `runs-on` line), which consumes GitHub Actions minutes at a **10x** multiplier compared to Linux runners on private repositories (public repositories have free standard runners). Keep this in mind before running frequent dry runs on a private fork.

## Optional Android Signing Secrets

If all four repository secrets are set, `build-android` signs the `.apk` with your keystore; otherwise it generates a temporary keystore for that run:

- `ANDROID_KEYSTORE_BASE64`: Base64-encoded `.keystore` / `.jks` file
- `ANDROID_KEYSTORE_PASSWORD`: Keystore password
- `ANDROID_KEY_ALIAS`: Key alias (defaults to `racelore`)
- `ANDROID_KEY_PASSWORD`: Key password (defaults to keystore password)

## Asset Origins

| Asset | Job | Runner |
| :--- | :--- | :--- |
| `racelore-v0.0.1-linux-amd64.deb` | `build-linux` | `ubuntu-22.04` |
| `racelore-v0.0.1-windows-x86_64-setup.exe` | `build-windows` | `ubuntu-22.04` |
| `racelore-v0.0.1-android.apk` | `build-android` | `ubuntu-22.04` |
| `racelore-v0.0.1-ios-unsigned.ipa` | `build-apple` | `macos-15` (`APPLE_RUNNER`) |
| `racelore-v0.0.1-macos.dmg` *(optional)* | `build-apple` | `macos-15` (`APPLE_RUNNER`) |
