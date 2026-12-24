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

## If a Release Failed (Delete and Re-push a Tag)

If you need to fix something after tagging and re-run the release from scratch:

```bash
git tag -d v0.0.1
git push --delete origin v0.0.1
# Make fixes, commit, and push main, then retag:
git tag v0.0.1
git push origin v0.0.1
```

For transient runner failures without code changes, you can also open the failed run in **Actions** and click **Re-run failed jobs** (`gh release upload` uses `--clobber`).

## Runner Cost Note (Private Repositories)

`build-ios` and `build-macos` both run on `macos-15` runners, which consume GitHub Actions minutes at a **10x** multiplier compared to Linux runners on private repositories (public repositories have free standard runners). Keep this in mind before running frequent dry runs on a private fork.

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
| `racelore-v0.0.1-ios-unsigned.ipa` | `build-ios` | `macos-15` |
| `racelore-v0.0.1-macos.dmg` *(optional)* | `build-macos` | `macos-15` |
