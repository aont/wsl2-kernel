#!/usr/bin/env bash
set -euxo pipefail

# Run this script *inside* the Singularity/Apptainer container.
# Expected layout in the current directory:
# - config.txt
# - WSL2-Linux-Kernel-linux-msft-wsl-<version>/

usage() {
  cat <<'USAGE'
Usage:
  build-wsl2-kernel.sh [-k <kernel_version>] [-w <workdir>]

Options:
  -k <kernel_version>  Kernel version suffix used in source directory name.
                       Default: uname -r stripped after the first '-'.
  -w <workdir>         Directory containing config.txt and source tree.
                       Default: current directory.

Outputs:
  - arch/x86/boot/bzImage
  - modules-<kernelrelease>.vhdx (generated via Microsoft's VHDX script)

Environment variables:
  KBUILD_BUILD_USER    Optional build user branding.
  KBUILD_BUILD_HOST    Optional build host branding.
USAGE
}

KERNEL_VERSION="$(uname -r | sed -e 's/-.*$//g')"
WORKDIR="$(pwd)"

while getopts ":k:w:h" opt; do
  case "$opt" in
    k) KERNEL_VERSION="$OPTARG" ;;
    w) WORKDIR="$OPTARG" ;;
    h)
      usage
      exit 0
      ;;
    :) echo "Error: option -$OPTARG requires an argument" >&2; usage; exit 1 ;;
    \?) echo "Error: invalid option -$OPTARG" >&2; usage; exit 1 ;;
  esac
done

SOURCE_DIR="${WORKDIR}/WSL2-Linux-Kernel-linux-msft-wsl-${KERNEL_VERSION}"
BASE_CONFIG="${WORKDIR}/config.txt"

if [[ ! -f "$BASE_CONFIG" ]]; then
  echo "Error: config file not found: $BASE_CONFIG" >&2
  exit 1
fi

if [[ ! -d "$SOURCE_DIR" ]]; then
  echo "Error: source directory not found: $SOURCE_DIR" >&2
  exit 1
fi

cd "$SOURCE_DIR"

ARTIFACTS_VHDX_SCRIPT_PATH="${SOURCE_DIR}/Microsoft/scripts/gen_artifacts_vhdx.sh"
MODULES_VHDX_SCRIPT_PATH="${SOURCE_DIR}/Microsoft/scripts/gen_modules_vhdx.sh"

if [[ ! -x "$ARTIFACTS_VHDX_SCRIPT_PATH" && ! -x "$MODULES_VHDX_SCRIPT_PATH" ]]; then
  echo "Error: neither Microsoft VHDX generation script was found or executable: $ARTIFACTS_VHDX_SCRIPT_PATH, $MODULES_VHDX_SCRIPT_PATH" >&2
  exit 1
fi

cp "$BASE_CONFIG" .config

config_args=(--file .config)
enabled_configs=()
module_configs=()
disabled_configs=()

add_enable_config() {
  local symbol="$1"

  config_args+=(--enable "$symbol")
  enabled_configs+=("$symbol")
}

add_module_config() {
  local symbol="$1"

  config_args+=(--module "$symbol")
  module_configs+=("$symbol")
}

add_optional_module_config() {
  local symbol="$1"
  local state

  state="$(./scripts/config --file "$BASE_CONFIG" --state "$symbol")"

  case "$state" in
    y)
      # Preserve existing built-in settings.
      ;;
    m|n)
      config_args+=(--module "$symbol")
      ;;
    *)
      echo "Error: unknown or unavailable Kconfig symbol: $symbol" >&2
      exit 1
      ;;
  esac
}

check_config_state() {
  local symbol="$1"
  local expected="$2"
  local actual

  actual="$(./scripts/config --file .config --state "$symbol")"
  if [[ "$actual" != "$expected" ]]; then
    echo "Error: $symbol expected state '$expected' but got '$actual'" >&2
    return 1
  fi
}

verify_config_states() {
  local symbol
  local mismatch_count=0

  for symbol in "${enabled_configs[@]}"; do
    if ! check_config_state "$symbol" y; then
      ((mismatch_count += 1))
    fi
  done

  for symbol in "${module_configs[@]}"; do
    if ! check_config_state "$symbol" m; then
      ((mismatch_count += 1))
    fi
  done

  for symbol in "${disabled_configs[@]}"; do
    if ! check_config_state "$symbol" n; then
      ((mismatch_count += 1))
    fi
  done

  if ((mismatch_count > 0)); then
    echo "Error: ${mismatch_count} config option(s) differed from the expected state" >&2
    exit 1
  fi
}

verify_enabled_config() {
  local symbol="$1"
  local actual

  actual="$(./scripts/config --file .config --state "$symbol")"

  case "$actual" in
    y|m)
      echo "OK: $symbol=$actual"
      ;;
    *)
      echo "Error: $symbol expected state 'y' or 'm' but got '$actual'" >&2
      exit 1
      ;;
  esac
}

add_module_config CONFIG_XFS_FS
add_module_config CONFIG_F2FS_FS
add_module_config CONFIG_BLK_DEV_NBD
add_module_config CONFIG_BCACHE
add_enable_config CONFIG_ANDROID_BINDER_IPC
config_args+=(--set-str CONFIG_ANDROID_BINDER_DEVICES "binder,hwbinder,vndbinder")
add_enable_config CONFIG_ANDROID_BINDERFS
add_enable_config CONFIG_NETFILTER
add_enable_config CONFIG_NETFILTER_ADVANCED
add_module_config CONFIG_IP_NF_IPTABLES
add_module_config CONFIG_IP_NF_FILTER
add_module_config CONFIG_IP_NF_MANGLE
add_module_config CONFIG_IP_NF_RAW
add_module_config CONFIG_IP_NF_TARGET_REJECT
add_module_config CONFIG_IP_NF_TARGET_MASQUERADE
add_module_config CONFIG_IP_NF_TARGET_REDIRECT
add_module_config CONFIG_IP_NF_MATCH_TTL
add_module_config CONFIG_NF_NAT
add_module_config CONFIG_NF_TABLES
add_module_config CONFIG_IP_NF_NAT
add_module_config CONFIG_NETFILTER_XT_TARGET_CHECKSUM
add_module_config CONFIG_NETFILTER_XTABLES
add_module_config CONFIG_NETFILTER_XT_MATCH_ADDRTYPE
add_module_config CONFIG_NETFILTER_XT_TARGET_REDIRECT
add_module_config CONFIG_NETFILTER_XT_TARGET_NETMAP
add_module_config CONFIG_NETFILTER_XT_MATCH_CONNTRACK
add_module_config CONFIG_BRIDGE
add_module_config CONFIG_BRIDGE_NETFILTER
add_enable_config CONFIG_STAGING
add_module_config CONFIG_NFT_COMPAT
add_module_config CONFIG_NFT_REDIR
add_module_config CONFIG_NFT_CT

# XFRM / IPsec support for strongSwan
add_module_config CONFIG_XFRM_USER
add_module_config CONFIG_XFRM_INTERFACE
add_module_config CONFIG_INET_ESP

# Preserve built-in crypto algorithms and request modules otherwise.
add_optional_module_config CONFIG_CRYPTO_AES
add_optional_module_config CONFIG_CRYPTO_CBC
add_optional_module_config CONFIG_CRYPTO_HMAC
add_optional_module_config CONFIG_CRYPTO_SHA1
add_optional_module_config CONFIG_CRYPTO_SHA256

add_enable_config CONFIG_MODULE_COMPRESS
add_enable_config CONFIG_MODULE_COMPRESS_XZ

./scripts/config "${config_args[@]}"
make olddefconfig
verify_config_states
verify_enabled_config CONFIG_CRYPTO_AES
verify_enabled_config CONFIG_CRYPTO_CBC
verify_enabled_config CONFIG_CRYPTO_HMAC
verify_enabled_config CONFIG_CRYPTO_SHA1
verify_enabled_config CONFIG_CRYPTO_SHA256

echo "KBUILD_BUILD_USER=${KBUILD_BUILD_USER:-<not set>}"
echo "KBUILD_BUILD_HOST=${KBUILD_BUILD_HOST:-<not set>}"

make -j"$(nproc)" bzImage modules
file arch/x86/boot/bzImage

KERNEL_RELEASE="$(make -s kernelrelease)"
MODULES_STAGE_DIR="$(mktemp -d)"
HEADERS_STAGE_DIR="$(mktemp -d)"
PERF_STAGE_DIR="$(mktemp -d)"
MODULES_VHDX_PATH="${SOURCE_DIR}/modules-${KERNEL_RELEASE}.vhdx"
trap 'rm -rf "${MODULES_STAGE_DIR}" "${HEADERS_STAGE_DIR}" "${PERF_STAGE_DIR}"' EXIT

if [[ -x "$ARTIFACTS_VHDX_SCRIPT_PATH" ]]; then
  make INSTALL_MOD_PATH="$MODULES_STAGE_DIR" modules_install
  make headers_install INSTALL_HDR_PATH="$HEADERS_STAGE_DIR"
  make -C tools/perf \
    NO_JEVENTS=1 NO_JVMTI=1 NO_LIBTRACEEVENT=1 \
    install DESTDIR="$PERF_STAGE_DIR" prefix=/

  "$ARTIFACTS_VHDX_SCRIPT_PATH" \
    "$MODULES_STAGE_DIR" \
    "$HEADERS_STAGE_DIR" \
    "$PERF_STAGE_DIR" \
    "$KERNEL_RELEASE" \
    "$MODULES_VHDX_PATH"
elif [[ -x "$MODULES_VHDX_SCRIPT_PATH" ]]; then
  make INSTALL_MOD_PATH="$MODULES_STAGE_DIR" modules_install

  # gen_modules_vhdx.sh uses losetup and requires elevated privileges on
  # GitHub-hosted runners.
  if command -v sudo >/dev/null 2>&1; then
    sudo "$MODULES_VHDX_SCRIPT_PATH" "$MODULES_STAGE_DIR" "$KERNEL_RELEASE" "$MODULES_VHDX_PATH"
    sudo chown "$(id -u):$(id -g)" "$MODULES_VHDX_PATH"
  else
    "$MODULES_VHDX_SCRIPT_PATH" "$MODULES_STAGE_DIR" "$KERNEL_RELEASE" "$MODULES_VHDX_PATH"
  fi
fi

echo
echo "Done. Kernel image: ${SOURCE_DIR}/arch/x86/boot/bzImage"
echo "Done. Kernel modules are built in: ${SOURCE_DIR}"
echo "Done. Kernel modules VHDX: ${MODULES_VHDX_PATH}"
