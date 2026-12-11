#!/bin/bash
# mybooks 桌面版第三方组件镜像：下载校验 + 发布为 GitHub Release 资产。
#
# 用法：
#   bash publish.sh            下载校验后创建/更新 release 并上传（默认）
#   bash publish.sh stage      仅下载到 assets/<tag>/ 并校验 sha256
#
# 资产名必须与上游一致，mybooks 的 desktop/installer/fetch_vendor.{ps1,py}
# 按文件名匹配固定 sha256；升级版本时两边要同步改。
set -euo pipefail

CALIBRE_VERSION="7.6.0"
FFMPEG_VERSION="9.1"
FFMPEG_STATIC_TAG="b6.1.1"
REPO="PoxenStudio/vendor-binaries"
ROOT="$(cd "$(dirname "$0")" && pwd)"
ASSETS="$ROOT/assets"

CALIBRE_TAG="calibre-$CALIBRE_VERSION"
FFMPEG_TAG="ffmpeg-$FFMPEG_VERSION"
STATIC_TAG="ffmpeg-static-$FFMPEG_STATIC_TAG"

CALIBRE_BASE="https://download.calibre-ebook.com/$CALIBRE_VERSION"
FFMPEG_BASE="https://github.com/GyanD/codexffmpeg/releases/download/$FFMPEG_VERSION"
STATIC_BASE="https://github.com/eugeneware/ffmpeg-static/releases/download/$FFMPEG_STATIC_TAG"

expected_sha() {
  case "$1" in
    "calibre-portable-installer-$CALIBRE_VERSION.exe") echo "37b18ea02e84f3642f7d0d4020d4a43e89a316247831fd8af005fd469894b30d" ;;
    "calibre-$CALIBRE_VERSION.dmg") echo "a7d6eaca6e3b8ff62b355da1cc897762d52ac148a1e1ce36a6eeb59006b240cb" ;;
    "calibre-$CALIBRE_VERSION-x86_64.txz") echo "b5b617c01017526848276fbc2e031406a42ad922b242e6d35eb1e63f2eb28ae8" ;;
    "calibre-$CALIBRE_VERSION-arm64.txz") echo "662b603d046165008a6f9dd535ce73eb262ba103e896a0d5cdf67aff36cf264d" ;;
    "ffmpeg-$FFMPEG_VERSION-essentials_build.zip") echo "b9bbbb3acece000cbeec994f856649354e52c773807841e78908374b24d658fd" ;;
    "ffmpeg-darwin-arm64.gz") echo "8923876afa8db5585022d7860ec7e589af192f441c56793971276d450ed3bbfa" ;;
    "ffmpeg-darwin-x64.gz") echo "929b375c1182d956c51f7ac25e0b2b0411fb01f6f407aa15c9758efeb4242106" ;;
    "ffmpeg-linux-arm64.gz") echo "754a678672298bc68156adff58aa7385a592c2b30b1d0ae8750c45c915c4bac0" ;;
    "ffmpeg-linux-x64.gz") echo "bfe8a8fc511530457b528c48d77b5737527b504a3797a9bc4866aeca69c2dffa" ;;
    "ffprobe-darwin-arm64.gz") echo "d986a8ec7b030899fe66a8a288ed809a3543338705a3ce178cfb85869c5d80be" ;;
    "ffprobe-darwin-x64.gz") echo "d4da574d6e2e197bd259b47d69cf262df9e312af24ad960444f6d806d3d4c186" ;;
    "ffprobe-linux-arm64.gz") echo "2ab6aba60ee84412dff9188720703376cb4e7aaf7e0b5e43aa8249f2acae5bf8" ;;
    "ffprobe-linux-x64.gz") echo "25d9b6ccb05e3d9de9e04e31e2506d8dd7f9f0418981965ac6df12e8d3afd067" ;;
    *) echo "" ;;
  esac
}

log() { echo "[vendor] $*"; }

fetch_one() {
  local url="$1" out="$2" name want actual attempt
  name="$(basename "$out")"
  want="$(expected_sha "$name")"
  if [ -f "$out" ]; then
    if [ -z "$want" ] || [ "$(sha256_of "$out")" = "$want" ]; then
      log "cached $name"
      return 0
    fi
    rm -f "$out"
  fi
  for attempt in 1 2 3; do
    log "download $url"
    if curl -sSL --fail --connect-timeout 30 --max-time 1800 -o "$out.part" "$url"; then
      mv "$out.part" "$out"
      if [ -z "$want" ]; then
        log "no pinned sha256 for $name, skip verify"
        return 0
      fi
      actual="$(sha256_of "$out")"
      if [ "$actual" = "$want" ]; then
        log "sha256 ok: $name"
        return 0
      fi
      rm -f "$out"
      log "sha256 mismatch: $name (expected=$want actual=$actual)"
    else
      rm -f "$out.part"
      log "download failed (attempt $attempt): $url"
    fi
    sleep $((attempt * 5))
  done
  echo "下载失败：$url" >&2
  return 1
}

sha256_of() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    sha256sum "$1" | awk '{print $1}'
  fi
}

stage_calibre() {
  local dir="$ASSETS/$CALIBRE_TAG"
  mkdir -p "$dir"
  fetch_one "$CALIBRE_BASE/calibre-portable-installer-$CALIBRE_VERSION.exe" "$dir/calibre-portable-installer-$CALIBRE_VERSION.exe"
  fetch_one "$CALIBRE_BASE/calibre-$CALIBRE_VERSION.dmg" "$dir/calibre-$CALIBRE_VERSION.dmg"
  fetch_one "$CALIBRE_BASE/calibre-$CALIBRE_VERSION-x86_64.txz" "$dir/calibre-$CALIBRE_VERSION-x86_64.txz"
  fetch_one "$CALIBRE_BASE/calibre-$CALIBRE_VERSION-arm64.txz" "$dir/calibre-$CALIBRE_VERSION-arm64.txz"
}

stage_ffmpeg() {
  local dir="$ASSETS/$FFMPEG_TAG"
  mkdir -p "$dir"
  fetch_one "$FFMPEG_BASE/ffmpeg-$FFMPEG_VERSION-essentials_build.zip" "$dir/ffmpeg-$FFMPEG_VERSION-essentials_build.zip"
}

stage_static() {
  local dir="$ASSETS/$STATIC_TAG" os arch name
  mkdir -p "$dir"
  for os in darwin linux; do
    for arch in arm64 x64; do
      for name in ffmpeg ffprobe; do
        fetch_one "$STATIC_BASE/$name-$os-$arch.gz" "$dir/$name-$os-$arch.gz"
      done
      fetch_one "$STATIC_BASE/$os-$arch.LICENSE" "$dir/$os-$arch.LICENSE"
    done
  done
}

write_sums() {
  local dir="$1"
  (cd "$dir" && for f in *; do
    [ "$f" = "SHA256SUMS.txt" ] && continue
    echo "$(sha256_of "$f")  $f"
  done > SHA256SUMS.txt)
  log "sums -> $dir/SHA256SUMS.txt"
}

publish_release() {
  local tag="$1" title="$2" notes="$3" dir="$4"
  shift 4
  if gh release view "$tag" --repo "$REPO" >/dev/null 2>&1; then
    log "release $tag exists, upload --clobber"
    gh release upload "$tag" "$@" --repo "$REPO" --clobber
  else
    gh release create "$tag" "$@" --repo "$REPO" --title "$title" --notes "$notes"
  fi
  gh release upload "$tag" "$dir/SHA256SUMS.txt" --repo "$REPO" --clobber
}

cmd="${1:-publish}"
case "$cmd" in
  stage|publish) ;;
  *) echo "用法：bash publish.sh [stage|publish]" >&2; exit 2 ;;
esac

stage_calibre
stage_ffmpeg
stage_static
write_sums "$ASSETS/$CALIBRE_TAG"
write_sums "$ASSETS/$FFMPEG_TAG"
write_sums "$ASSETS/$STATIC_TAG"

if [ "$cmd" = "stage" ]; then
  log "完成：$ASSETS"
  exit 0
fi

command -v gh >/dev/null 2>&1 || { echo "需要 gh：brew install gh && gh auth login" >&2; exit 2; }

publish_release "$CALIBRE_TAG" "calibre $CALIBRE_VERSION" \
  "unmodified official calibre $CALIBRE_VERSION binaries
source: https://github.com/kovidgoyal/calibre/tree/v$CALIBRE_VERSION
upstream: $CALIBRE_BASE/
license: GPL-3.0" "$ASSETS/$CALIBRE_TAG" "$ASSETS/$CALIBRE_TAG"/*

publish_release "$FFMPEG_TAG" "FFmpeg $FFMPEG_VERSION (gyan.dev essentials)" \
  "unmodified gyan.dev essentials build of FFmpeg $FFMPEG_VERSION
upstream: https://www.gyan.dev/ffmpeg/builds/packages/
mirror of: $FFMPEG_BASE/
license: GPL-3.0-or-later" "$ASSETS/$FFMPEG_TAG" "$ASSETS/$FFMPEG_TAG"/*

publish_release "$STATIC_TAG" "ffmpeg-static $FFMPEG_STATIC_TAG" \
  "unmodified eugeneware/ffmpeg-static $FFMPEG_STATIC_TAG binaries
upstream: $STATIC_BASE/
license: GPL-3.0" "$ASSETS/$STATIC_TAG" "$ASSETS/$STATIC_TAG"/*

log "发布完成：https://github.com/$REPO/releases"
