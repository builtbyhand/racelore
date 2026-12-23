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
3. Create and push the release tag:
   ```bash
   git tag v0.0.1
   git push origin v0.0.1
   ```
   Pushing a `v*` tag triggers `.github/workflows/release.yml` and publishes a GitHub Pre-Release using `docs/release/v0.0.1.md`.

## Dry Run (No Publish)

In GitHub Actions, run the **Release** workflow manually (`workflow_dispatch`) with `dry_run: true`. All build jobs run and upload workflow artifacts, and the `release` publish job is skipped.

## Optional Android Signing Secrets

If all four repository secrets are set, `build-android` signs the `.apk` with your keystore; otherwise it generates a temporary keystore for that run:

- `ANDROID_KEYSTORE_BASE64`: Base64-encoded `.keystore` / `.jks` file
- `ANDROID_KEYSTORE_PASSWORD`: Keystore password
- `ANDROID_KEY_ALIAS`: Key alias (defaults to `racelore`)
- `ANDROID_KEY_PASSWORD`: Key password (defaults to keystore password)

## Re-running a Failed Job

Open the failed workflow run in the **Actions** tab and click **Re-run failed jobs**. The `release` job uses `--clobber` when updating an existing tag release, so re-runs safely replace assets.

## Asset Origins

| Asset | Job | Runner |
| :--- | :--- | :--- |
| `racelore-v0.0.1-linux-amd64.deb` | `build-linux` | `ubuntu-22.04` |
| `racelore-v0.0.1-windows-x86_64-setup.exe` | `build-windows` | `ubuntu-22.04` |
| `racelore-v0.0.1-android.apk` | `build-android` | `ubuntu-22.04` |
| `racelore-v0.0.1-ios-unsigned.ipa` | `build-ios` | `macos-15` |
| `racelore-v0.0.1-macos.dmg` *(optional)* | `build-macos` | `macos-15` |
