#!/bin/bash

# Rime macOS Quickstart
# Installs a tested Squirrel release, a pinned Rime Ice snapshot, and this
# repository's final user configuration. Compatible with macOS Bash 3.2.

set -euo pipefail

PROJECT_NAME="Rime macOS Quickstart"
SQUIRREL_VERSION="1.1.2"
SQUIRREL_PKG_SHA256="614746013212937623d5bbab9901e9c43d1ec937aa32307d6b6092a05e308287"
SQUIRREL_PKG_URL="https://github.com/rime/squirrel/releases/download/${SQUIRREL_VERSION}/Squirrel-${SQUIRREL_VERSION}.pkg"
RIME_ICE_REF="3a543652a42c21904c62bd881d65e987600f0722"
RIME_ICE_SHA256="0c7f2a866d1d1685cd464d632b41c821280caf83fab188f53905efb7dc0bf9d7"
RIME_ICE_URL="https://github.com/iDvel/rime-ice/archive/${RIME_ICE_REF}.tar.gz"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${SCRIPT_DIR}/config"
SQUIRREL_APP="/Library/Input Methods/Squirrel.app"
SQUIRREL_BIN="${SQUIRREL_APP}/Contents/MacOS/Squirrel"
RIME_DEPLOYER="${SQUIRREL_APP}/Contents/MacOS/rime_deployer"
RIME_DIR="${HOME}/Library/Rime"

CONFIG_ONLY=0
REINSTALL_SQUIRREL=0
ACTIVATE=1
TMP_ROOT=""
STAGING_DIR=""
BACKUP_DIR=""
ORIGINAL_CONFIG_MOVED=0
NEW_CONFIG_INSTALLED=0

log() {
  printf '\n==> %s\n' "$*"
}

note() {
  printf '    %s\n' "$*"
}

warn() {
  printf '警告：%s\n' "$*" >&2
}

die() {
  printf '错误：%s\n' "$*" >&2
  exit 1
}

usage() {
  cat <<'EOF'
用法：./install.sh [选项]

选项：
  --config-only          不安装鼠须管，只安装/刷新 Rime 配置
  --reinstall-squirrel   即使已经安装，也重新安装已验证的鼠须管版本
  --target DIR           将 Rime 用户文件安装到指定目录（测试用途）
  --no-activate          不注册输入源、不让鼠须管重新部署（测试用途）
  -h, --help             显示帮助

正常安装不要使用 sudo 运行整个脚本；脚本仅在安装官方 pkg 时自行请求权限。
EOF
}

cleanup() {
  status=$?

  if [ "$status" -ne 0 ] && { [ "$NEW_CONFIG_INSTALLED" -eq 1 ] || [ "$ORIGINAL_CONFIG_MOVED" -eq 1 ]; }; then
    warn "安装中断，正在恢复原配置。"
    if [ "$NEW_CONFIG_INSTALLED" -eq 1 ] && [ -e "$RIME_DIR" ]; then
      /bin/rm -rf "$RIME_DIR"
    fi
    if [ "$ORIGINAL_CONFIG_MOVED" -eq 1 ] && [ -n "$BACKUP_DIR" ] && [ -d "$BACKUP_DIR" ]; then
      /bin/mv "$BACKUP_DIR" "$RIME_DIR"
    fi
  fi

  if [ -n "$TMP_ROOT" ] && [ -d "$TMP_ROOT" ]; then
    /bin/rm -rf "$TMP_ROOT"
  fi

  if [ "$status" -ne 0 ]; then
    printf '\n安装未完成，原有 Rime 配置已尽可能保留。\n' >&2
  fi
}

trap cleanup EXIT
trap 'exit 130' INT TERM

verify_sha256() {
  file=$1
  expected=$2
  actual=$(/usr/bin/shasum -a 256 "$file" | /usr/bin/awk '{print $1}')
  if [ "$actual" != "$expected" ]; then
    die "校验失败：$(basename "$file") 的 SHA-256 与已验证版本不一致。"
  fi
}

download() {
  url=$1
  destination=$2
  /usr/bin/curl --fail --location --retry 3 --connect-timeout 20 \
    --progress-bar --output "$destination" "$url"
}

installed_squirrel_version() {
  if [ -r "${SQUIRREL_APP}/Contents/Info.plist" ]; then
    /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
      "${SQUIRREL_APP}/Contents/Info.plist" 2>/dev/null || true
  fi
}

install_squirrel() {
  if [ "$CONFIG_ONLY" -eq 1 ]; then
    [ -x "$SQUIRREL_BIN" ] || die "--config-only 需要系统已经安装鼠须管。"
    note "已跳过鼠须管安装。"
    return
  fi

  if [ -x "$SQUIRREL_BIN" ] && [ "$REINSTALL_SQUIRREL" -eq 0 ]; then
    current_version=$(installed_squirrel_version)
    note "检测到鼠须管 ${current_version:-未知版本}，保留现有应用。"
    if [ -n "$current_version" ] && [ "$current_version" != "$SQUIRREL_VERSION" ]; then
      warn "本项目验证版本为 ${SQUIRREL_VERSION}；如需覆盖安装，请使用 --reinstall-squirrel。"
    fi
    return
  fi

  log "下载鼠须管 ${SQUIRREL_VERSION}"
  pkg_file="${TMP_ROOT}/Squirrel-${SQUIRREL_VERSION}.pkg"
  download "$SQUIRREL_PKG_URL" "$pkg_file"
  verify_sha256 "$pkg_file" "$SQUIRREL_PKG_SHA256"
  /usr/sbin/pkgutil --check-signature "$pkg_file" >/dev/null \
    || die "鼠须管安装包的 Apple Installer 签名验证失败。"

  log "安装官方鼠须管（macOS 将请求管理员密码）"
  /usr/bin/sudo /usr/sbin/installer -pkg "$pkg_file" -target /
  [ -x "$SQUIRREL_BIN" ] || die "安装完成后未找到鼠须管程序。"
}

prepare_rime_config() {
  log "下载已验证的雾凇拼音词库"
  archive="${TMP_ROOT}/rime-ice-${RIME_ICE_REF}.tar.gz"
  extract_root="${TMP_ROOT}/rime-ice"
  /bin/mkdir -p "$extract_root"
  download "$RIME_ICE_URL" "$archive"
  verify_sha256 "$archive" "$RIME_ICE_SHA256"
  /usr/bin/tar -xzf "$archive" -C "$extract_root"

  upstream_dir="${extract_root}/rime-ice-${RIME_ICE_REF}"
  [ -d "$upstream_dir" ] || die "无法识别雾凇拼音压缩包目录。"

  STAGING_DIR="${TMP_ROOT}/staging"
  /bin/mkdir -p "$STAGING_DIR"

  for directory in cn_dicts en_dicts lua opencc; do
    [ -d "${upstream_dir}/${directory}" ] \
      || die "雾凇拼音缺少目录：${directory}"
    /usr/bin/ditto "${upstream_dir}/${directory}" "${STAGING_DIR}/${directory}"
  done

  for source_file in "${upstream_dir}"/*.yaml "${upstream_dir}"/*.txt; do
    [ -f "$source_file" ] || continue
    /usr/bin/ditto "$source_file" "${STAGING_DIR}/$(basename "$source_file")"
  done

  for custom_file in default.custom.yaml rime_ice.custom.yaml squirrel.custom.yaml; do
    [ -f "${CONFIG_DIR}/${custom_file}" ] \
      || die "项目缺少配置文件：config/${custom_file}"
    /usr/bin/ditto "${CONFIG_DIR}/${custom_file}" "${STAGING_DIR}/${custom_file}"
  done

  log "在隔离目录编译并验证 Rime 配置"
  if [ -x /usr/bin/ruby ]; then
    /usr/bin/ruby -e \
      'require "yaml"; ARGV.each { |file| YAML.load_file(file) }' \
      "${STAGING_DIR}/default.custom.yaml" \
      "${STAGING_DIR}/rime_ice.custom.yaml" \
      "${STAGING_DIR}/squirrel.custom.yaml"
  fi
  "$RIME_DEPLOYER" --build "$STAGING_DIR" "$STAGING_DIR" "${STAGING_DIR}/build"

  [ -f "${STAGING_DIR}/build/default.yaml" ] \
    || die "Rime 全局配置未能成功编译。"
  [ -f "${STAGING_DIR}/build/rime_ice.schema.yaml" ] \
    || die "雾凇拼音方案未能成功编译。"
}

install_rime_config() {
  log "安装最终配置"
  parent_dir=$(dirname "$RIME_DIR")
  /bin/mkdir -p "$parent_dir"

  if [ -e "$RIME_DIR" ] && [ ! -d "$RIME_DIR" ]; then
    die "目标路径存在但不是目录：${RIME_DIR}"
  fi

  if [ -d "$RIME_DIR" ]; then
    timestamp=$(/bin/date '+%Y%m%d-%H%M%S')
    BACKUP_DIR="${RIME_DIR}.backup-${timestamp}"
    /bin/mv "$RIME_DIR" "$BACKUP_DIR"
    ORIGINAL_CONFIG_MOVED=1
    note "原配置已备份到：${BACKUP_DIR}"
  fi

  /bin/mv "$STAGING_DIR" "$RIME_DIR"
  STAGING_DIR=""
  NEW_CONFIG_INSTALLED=1
}

activate_squirrel() {
  if [ "$ACTIVATE" -eq 0 ]; then
    note "已跳过输入源注册与重新部署。"
    return
  fi

  log "注册输入源并让鼠须管加载新配置"
  "$SQUIRREL_BIN" --register-input-source >/dev/null 2>&1 || true
  "$SQUIRREL_BIN" --enable-input-source im.rime.inputmethod.Squirrel.Hans \
    >/dev/null 2>&1 || true

  if ! "$SQUIRREL_BIN" --reload; then
    warn "自动重新部署未完成；请从菜单栏鼠须管菜单中手动选择“重新部署”。"
  fi
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --config-only)
      CONFIG_ONLY=1
      shift
      ;;
    --reinstall-squirrel)
      REINSTALL_SQUIRREL=1
      shift
      ;;
    --target)
      [ "$#" -ge 2 ] || die "--target 后需要目录路径。"
      RIME_DIR=$2
      shift 2
      ;;
    --no-activate)
      ACTIVATE=0
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      die "未知选项：$1"
      ;;
  esac
done

[ "$(/usr/bin/uname -s)" = "Darwin" ] || die "本脚本只能在 macOS 上运行。"
macos_major=$(/usr/bin/sw_vers -productVersion | /usr/bin/cut -d. -f1)
[ "$macos_major" -ge 13 ] || die "鼠须管 ${SQUIRREL_VERSION} 需要 macOS 13 或更高版本。"
[ "$RIME_DIR" != "/" ] && [ -n "$RIME_DIR" ] || die "拒绝使用不安全的目标路径。"

for required_file in default.custom.yaml rime_ice.custom.yaml squirrel.custom.yaml; do
  [ -f "${CONFIG_DIR}/${required_file}" ] \
    || die "请从完整仓库目录运行脚本；缺少 config/${required_file}。"
done

TMP_ROOT=$(/usr/bin/mktemp -d "${TMPDIR%/}/rime-macos-quickstart.XXXXXX")

printf '%s\n' "$PROJECT_NAME"
note "目标目录：${RIME_DIR}"

install_squirrel
[ -x "$RIME_DEPLOYER" ] || die "未找到 rime_deployer。"
prepare_rime_config
install_rime_config
activate_squirrel

NEW_CONFIG_INSTALLED=0
ORIGINAL_CONFIG_MOVED=0

printf '\n安装完成。\n'
printf '1. 在菜单栏输入法菜单中选择“鼠须管”。\n'
printf '2. 系统设置 → 键盘 → 文字输入 → 编辑，关闭“使用大写锁定键切换…”选项。\n'
printf '3. 如果鼠须管没有出现在输入法菜单，请注销并重新登录 macOS。\n'
if [ -n "$BACKUP_DIR" ]; then
  printf '4. 旧配置备份：%s\n' "$BACKUP_DIR"
fi

exit 0
