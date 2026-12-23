#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

MODE="check"
NEW_VER=""
NEW_CODE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check) MODE="check"; shift ;;
    --sync) MODE="sync"; shift ;;
    --set)
      MODE="set"
      NEW_VER="${2:-}"
      NEW_CODE="${3:-1}"
      shift 3 || { echo "Usage: $0 [--check | --sync | --set <version> [build_code]]" >&2; exit 2; }
      ;;
    *)
      echo "Usage: $0 [--check | --sync | --set <version> [build_code]]" >&2
      exit 2
      ;;
  esac
done

if [[ "$MODE" == "set" ]]; then
  if [[ -z "$NEW_VER" ]]; then
    echo "ERROR: version cannot be empty" >&2
    exit 1
  fi
  python3 - "$NEW_VER" "$NEW_CODE" <<'PY'
import pathlib, re, sys
ver, code = sys.argv[1], sys.argv[2]
p = pathlib.Path("project.godot")
txt = p.read_text()
if re.search(r'^config/version=".*"', txt, re.M):
    txt = re.sub(r'^config/version=".*"', f'config/version="{ver}"', txt, flags=re.M)
else:
    txt = txt.replace('config/name="Racelore"\n', f'config/name="Racelore"\nconfig/version="{ver}"\n', 1)
p.write_text(txt)
PY
fi

VER="$(grep -E '^config/version=' project.godot | head -n1 | cut -d'"' -f2)"
if [[ -z "$VER" ]]; then
  echo "ERROR: config/version missing in project.godot" >&2
  exit 1
fi
CODE="${NEW_CODE:-1}"

python3 - "$MODE" "$VER" "$CODE" <<'PY'
import pathlib, re, sys

mode, ver, code = sys.argv[1], sys.argv[2], sys.argv[3]

ep_path = pathlib.Path("export_presets.cfg")
ep = ep_path.read_text()

checks = [
    ("export_presets.cfg version/name", r'version/name="([^"]+)"', f'version/name="{ver}"'),
    ("export_presets.cfg file_version", r'application/file_version="([^"]+)"', f'application/file_version="{ver}"'),
    ("export_presets.cfg product_version", r'application/product_version="([^"]+)"', f'application/product_version="{ver}"'),
    ("export_presets.cfg short_version", r'application/short_version="([^"]+)"', f'application/short_version="{ver}"'),
]

if mode in ("sync", "set"):
    for label, pat, rep in checks:
        ep = re.sub(pat, rep, ep)
    ep = re.sub(r'version/code=\d+', f'version/code={code}', ep)
    ep_path.write_text(ep)

    deb_path = pathlib.Path("packaging/linux/control")
    deb_txt = re.sub(r'^Version: .*', f'Version: {ver}', deb_path.read_text(), flags=re.M)
    deb_path.write_text(deb_txt)

    nsi_path = pathlib.Path("packaging/windows/racelore.nsi")
    nsi_txt = nsi_path.read_text()
    nsi_txt = re.sub(r'!define APP_VERSION "[^"]+"', f'!define APP_VERSION "{ver}"', nsi_txt)
    nsi_txt = re.sub(r'racelore-v[0-9.]+-windows-x86_64-setup\.exe', f'racelore-v{ver}-windows-x86_64-setup.exe', nsi_txt)
    nsi_path.write_text(nsi_txt)
    print(f"Synced all targets to version {ver}")
else:
    errs = []
    for label, pat, _ in checks:
        matches = re.findall(pat, ep)
        if not matches or any(m != ver for m in matches):
            errs.append(f"{label}: expected all '{ver}', found {matches}")
    deb_m = re.search(r'^Version: (.+)$', pathlib.Path("packaging/linux/control").read_text(), re.M)
    if not deb_m or deb_m.group(1).strip() != ver:
        errs.append(f"packaging/linux/control Version: expected '{ver}', found '{deb_m.group(1) if deb_m else None}'")
    nsi_txt = pathlib.Path("packaging/windows/racelore.nsi").read_text()
    nsi_m = re.search(r'!define APP_VERSION "([^"]+)"', nsi_txt)
    if not nsi_m or nsi_m.group(1) != ver:
        errs.append(f"packaging/windows/racelore.nsi APP_VERSION: expected '{ver}', found '{nsi_m.group(1) if nsi_m else None}'")
    if errs:
        for e in errs:
            print("VERSION MISMATCH:", e, file=sys.stderr)
        sys.exit(1)
    print(f"VERSION OK: {ver} (all presets, .deb control, NSIS installer match)")
PY
