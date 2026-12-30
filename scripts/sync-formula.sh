#!/usr/bin/env bash
# Sync Formula/osprey.rb (stable/beta) and Formula/osprey-nightly.rb (nightly)
# from published GitHub releases in grayslawson/osprey.
#
# Environment variables:
#   TAP_DIR        Target tap checkout directory (default: .)
#   CHANNEL        auto | stable | beta (default: auto)
#   SYNC_MODE      all | stable | nightly (default: all)
#   INPUT_VERSION  Optional explicit version for Formula/osprey.rb (e.g. 0.9.0b8)
#   GITHUB_TOKEN   Optional GitHub token for higher API rate limits
#   GITHUB_OUTPUT  Optional GitHub Actions output file
#   UPSTREAM_REPO  Upstream GitHub repository (default: grayslawson/osprey)
set -euo pipefail

TAP_DIR="${TAP_DIR:-.}"
CHANNEL="${CHANNEL:-auto}"
SYNC_MODE="${SYNC_MODE:-all}"
INPUT_VERSION="${INPUT_VERSION:-}"
UPSTREAM_REPO="${UPSTREAM_REPO:-grayslawson/osprey}"

case "$CHANNEL" in
  auto|stable|beta) ;;
  *) echo "Invalid CHANNEL: $CHANNEL (expected auto, stable, or beta)" >&2; exit 1 ;;
esac

case "$SYNC_MODE" in
  all|stable|nightly) ;;
  *) echo "Invalid SYNC_MODE: $SYNC_MODE (expected all, stable, or nightly)" >&2; exit 1 ;;
esac

case "$UPSTREAM_REPO" in
  *[!0-9A-Za-z._/-]*|'') echo "Invalid UPSTREAM_REPO: $UPSTREAM_REPO" >&2; exit 1 ;;
esac

emit_output() {
  local key="$1" val="$2"
  if [ -n "${GITHUB_OUTPUT:-}" ]; then
    printf '%s=%s\n' "$key" "$val" >> "$GITHUB_OUTPUT"
  fi
}

github_get() {
  local url="$1"
  local -a args=(-sSL -w $'\n%{http_code}' -H 'Accept: application/vnd.github+json' -H 'X-GitHub-Api-Version: 2022-11-28')
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    args+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
  fi
  curl "${args[@]}" "$url"
}

compute_sha256() {
  local file="$1"
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$file" | cut -d' ' -f1
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$file" | cut -d' ' -f1
  else
    echo "Neither sha256sum nor shasum is available" >&2
    exit 1
  fi
}

download_and_hash() {
  local tag="$1"
  local url="https://github.com/${UPSTREAM_REPO}/archive/refs/tags/${tag}.tar.gz"
  local tmp_file
  tmp_file="$(mktemp "${tmp_dir}/archive-XXXXXX.tar.gz")"
  curl -fsSL -o "$tmp_file" "$url"
  compute_sha256 "$tmp_file"
}

render_stable_formula() {
  local version="$1" tag="$2" checksum="$3" out_file="$4"
  local url="https://github.com/${UPSTREAM_REPO}/archive/refs/tags/${tag}.tar.gz"
  local has_nightly="${5:-0}"
  python3 - "$version" "$url" "$checksum" "$UPSTREAM_REPO" "$out_file" "$has_nightly" <<'PY'
import sys
from pathlib import Path

version, url, checksum, repo, out_file, has_nightly = sys.argv[1:7]
conflict_line = (
    '\n  conflicts_with "osprey-nightly", because: "both install osprey and osprey-doctor binaries"'
    if has_nightly == "1"
    else ""
)
content = f'''class Osprey < Formula
  desc "ONVIF/RTSP controller and CLI for supported Ubiquiti PTZ cameras"
  homepage "https://github.com/{repo}"
  url "{url}"
  version "{version}"
  sha256 "{checksum}"
  license "MIT"
  head "https://github.com/{repo}.git", branch: "main"

  livecheck do
    url :stable
    regex(/^v?(\\d+(?:\\.\\d+)+(?:(?:a|b|rc)\\d+)?)$/i)
    strategy :github_releases
  end

  depends_on "python@3.13"{conflict_line}

  def install
    libexec.install "VERSION", "src", "pyunifiwire", "scripts"

    (bin/"osprey").write <<~SH
      #!/bin/sh
      set -eu
      export PYTHONPATH="#{{libexec}}/src:#{{libexec}}/pyunifiwire/src${{PYTHONPATH:+:$PYTHONPATH}}"
      exec "#{{formula_opt_bin("python@3.13")}}/python3.13" -m osprey "$@"
    SH

    (bin/"osprey-doctor").write <<~SH
      #!/bin/sh
      set -eu
      export PATH="#{{formula_opt_bin("python@3.13")}}:$PATH"
      exec "#{{libexec}}/scripts/osprey-doctor.sh" "$@"
    SH

    chmod 0755, bin/"osprey", bin/"osprey-doctor"
  end

  test do
    if build.head?
      assert_match(/\\A\\d+\\.\\d+\\.\\d+/, shell_output("#{{bin}}/osprey version").strip)
    else
      assert_equal version.to_s, shell_output("#{{bin}}/osprey version").strip
    end
    assert_match "usage: osprey", shell_output("#{{bin}}/osprey --help")
  end
end
'''
Path(out_file).write_text(content, encoding="utf-8", newline="\n")
PY
}

render_nightly_formula() {
  local version="$1" tag="$2" checksum="$3" out_file="$4"
  local url="https://github.com/${UPSTREAM_REPO}/archive/refs/tags/${tag}.tar.gz"
  python3 - "$version" "$url" "$checksum" "$UPSTREAM_REPO" "$out_file" <<'PY'
import sys
from pathlib import Path

version, url, checksum, repo, out_file = sys.argv[1:6]
content = f'''class OspreyNightly < Formula
  desc "ONVIF/RTSP controller and CLI for supported Ubiquiti PTZ cameras (nightly)"
  homepage "https://github.com/{repo}"
  url "{url}"
  version "{version}"
  sha256 "{checksum}"
  license "MIT"

  livecheck do
    skip "Updated automatically from nightly-YYYYMMDD snapshots"
  end

  depends_on "python@3.13"
  conflicts_with "osprey", because: "both install osprey and osprey-doctor binaries"

  def install
    libexec.install "VERSION", "src", "pyunifiwire", "scripts"

    (bin/"osprey").write <<~SH
      #!/bin/sh
      set -eu
      export PYTHONPATH="#{{libexec}}/src:#{{libexec}}/pyunifiwire/src${{PYTHONPATH:+:$PYTHONPATH}}"
      exec "#{{formula_opt_bin("python@3.13")}}/python3.13" -m osprey "$@"
    SH

    (bin/"osprey-doctor").write <<~SH
      #!/bin/sh
      set -eu
      export PATH="#{{formula_opt_bin("python@3.13")}}:$PATH"
      exec "#{{libexec}}/scripts/osprey-doctor.sh" "$@"
    SH

    chmod 0755, bin/"osprey", bin/"osprey-doctor"
  end

  test do
    assert_match(/\\A\\d+\\.\\d+\\.\\d+/, shell_output("#{{bin}}/osprey version").strip)
    assert_match "usage: osprey", shell_output("#{{bin}}/osprey --help")
  end
end
'''
Path(out_file).write_text(content, encoding="utf-8", newline="\n")
PY
}

extract_formula_version() {
  local formula_file="$1"
  if [ -f "$formula_file" ]; then
    sed -nE 's/^  version "([^"]+)"$/\1/p' "$formula_file" | head -n 1
  fi
}

pick_stable_release() {
  local releases_file="$1" mode="$2"
  python3 - "$releases_file" "$mode" <<'PY'
import json, re, sys
from pathlib import Path

releases = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
mode = sys.argv[2]
pattern = re.compile(r"^v(\d+)\.(\d+)\.(\d+)(?:(a|b|rc)(\d+))?$")
stage_rank = {"a": 0, "b": 1, "rc": 2, None: 3}

candidates = []
for rel in releases:
    if rel.get("draft"):
        continue
    tag = rel.get("tag_name", "")
    if tag.startswith("nightly-") or ".dev" in tag:
        continue
    m = pattern.match(tag)
    if not m:
        continue
    major, minor, patch, stage, num = m.groups()
    if mode == "stable" and stage is not None:
        continue
    key = (
        int(major),
        int(minor),
        int(patch),
        stage_rank[stage],
        int(num) if num is not None else 0,
        rel.get("published_at") or "",
    )
    candidates.append((key, tag))

if not candidates:
    print("")
else:
    candidates.sort(key=lambda item: item[0], reverse=True)
    print(candidates[0][1])
PY
}

pick_nightly_release() {
  local releases_file="$1"
  python3 - "$releases_file" <<'PY'
import json, re, sys
from pathlib import Path

releases = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
tag_re = re.compile(r"^nightly-(\d{8})$")
ver_re = re.compile(r"\b(\d+\.\d+\.\d+(?:(?:a|b|rc)\d+)?\.dev\d+)\b")

candidates = []
for rel in releases:
    if rel.get("draft"):
        continue
    tag = rel.get("tag_name", "")
    m = tag_re.match(tag)
    if not m:
        continue
    date_str = m.group(1)
    published = rel.get("published_at") or ""
    title = rel.get("name") or ""
    vm = ver_re.search(title)
    version = vm.group(1) if vm else f"0.0.0.dev{date_str}"
    candidates.append(((date_str, published), tag, version))

if not candidates:
    print("")
else:
    candidates.sort(key=lambda item: item[0], reverse=True)
    _, tag, version = candidates[0]
    print(f"{tag}\t{version}")
PY
}

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT

mkdir -p "${TAP_DIR}/Formula"

releases_file=""
fetch_releases_list() {
  if [ -n "$releases_file" ]; then
    return 0
  fi
  local resp code body
  resp="$(github_get "https://api.github.com/repos/${UPSTREAM_REPO}/releases?per_page=30")"
  code="${resp##*$'\n'}"
  body="${resp%$'\n'*}"
  if [ "$code" -lt 200 ] || [ "$code" -ge 300 ]; then
    echo "GitHub API /releases returned HTTP ${code}" >&2
    exit 1
  fi
  releases_file="${tmp_dir}/releases.json"
  printf '%s' "$body" > "$releases_file"
}

sync_stable() {
  local tag="" version=""
  if [ -n "$INPUT_VERSION" ]; then
    version="${INPUT_VERSION#v}"
    if ! printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+((a|b|rc)[0-9]+)?$'; then
      echo "Invalid stable/beta version: ${INPUT_VERSION}" >&2
      exit 1
    fi
    tag="v${version}"
  elif [ "$CHANNEL" = "beta" ]; then
    fetch_releases_list
    tag="$(pick_stable_release "$releases_file" "beta")"
  else
    local resp code body
    resp="$(github_get "https://api.github.com/repos/${UPSTREAM_REPO}/releases/latest")"
    code="${resp##*$'\n'}"
    body="${resp%$'\n'*}"
    if [ "$code" = "404" ]; then
      if [ "$CHANNEL" = "stable" ]; then
        echo "No final release yet; skipping Formula/osprey.rb (channel=stable)." >&2
        return 0
      fi
      echo "No final release yet (HTTP 404); falling back to newest beta/rc release." >&2
      fetch_releases_list
      tag="$(pick_stable_release "$releases_file" "auto")"
    elif [ "$code" -lt 200 ] || [ "$code" -ge 300 ]; then
      echo "GitHub API /releases/latest returned HTTP ${code}" >&2
      exit 1
    else
      tag="$(printf '%s' "$body" | python3 -c 'import json,sys; r=json.load(sys.stdin); print("" if r.get("draft") or r.get("prerelease") else r.get("tag_name", ""))')"
    fi
  fi

  if [ -z "$tag" ]; then
    echo "No eligible stable/beta release found; leaving Formula/osprey.rb unchanged." >&2
    return 0
  fi

  version="${tag#v}"
  if ! printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+((a|b|rc)[0-9]+)?$'; then
    echo "Refusing unexpected release tag for Formula/osprey.rb: ${tag}" >&2
    exit 1
  fi

  local target="${TAP_DIR}/Formula/osprey.rb"
  local old_version checksum rendered
  old_version="$(extract_formula_version "$target" || true)"
  checksum="$(download_and_hash "$tag")"
  local rendered="${tmp_dir}/osprey.rb"
  local has_nightly=0
  if [ -f "${TAP_DIR}/Formula/osprey-nightly.rb" ]; then
    has_nightly=1
  fi
  render_stable_formula "$version" "$tag" "$checksum" "$rendered" "$has_nightly"

  emit_output "stable_tag" "$tag"
  emit_output "stable_version" "$version"

  if [ -f "$target" ] && cmp -s "$rendered" "$target"; then
    echo "Formula/osprey.rb is already up to date at ${version} (${checksum})."
    emit_output "stable_changed" "false"
    emit_output "stable_advanced" "false"
  else
    cp "$rendered" "$target"
    echo "Updated Formula/osprey.rb to ${version} (${tag}, ${checksum})."
    emit_output "stable_changed" "true"
    if [ "$old_version" != "$version" ]; then
      emit_output "stable_advanced" "true"
    else
      emit_output "stable_advanced" "false"
    fi
  fi
}

sync_nightly() {
  fetch_releases_list
  local picked tag version target checksum rendered
  picked="$(pick_nightly_release "$releases_file")"
  if [ -z "$picked" ]; then
    echo "No nightly-* release published yet; skipping Formula/osprey-nightly.rb." >&2
    emit_output "nightly_changed" "false"
    return 0
  fi

  tag="${picked%%$'\t'*}"
  version="${picked#*$'\t'}"

  if ! printf '%s' "$tag" | grep -Eq '^nightly-[0-9]{8}$'; then
    echo "Refusing unexpected nightly tag: ${tag}" >&2
    exit 1
  fi
  if ! printf '%s' "$version" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+((a|b|rc)[0-9]+)?\.dev[0-9]+$'; then
    echo "Refusing unexpected nightly version: ${version}" >&2
    exit 1
  fi

  target="${TAP_DIR}/Formula/osprey-nightly.rb"
  checksum="$(download_and_hash "$tag")"
  rendered="${tmp_dir}/osprey-nightly.rb"
  render_nightly_formula "$version" "$tag" "$checksum" "$rendered"

  emit_output "nightly_tag" "$tag"
  emit_output "nightly_version" "$version"

  if [ -f "$target" ] && cmp -s "$rendered" "$target"; then
    echo "Formula/osprey-nightly.rb is already up to date at ${version} (${tag}, ${checksum})."
    emit_output "nightly_changed" "false"
  else
    cp "$rendered" "$target"
    echo "Updated Formula/osprey-nightly.rb to ${version} (${tag}, ${checksum})."
    emit_output "nightly_changed" "true"
  fi
}

if [ "$SYNC_MODE" = "all" ] || [ "$SYNC_MODE" = "nightly" ]; then
  sync_nightly
fi

if [ "$SYNC_MODE" = "all" ] || [ "$SYNC_MODE" = "stable" ]; then
  sync_stable
fi
