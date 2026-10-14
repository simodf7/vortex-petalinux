#!/bin/bash
set -euo pipefail

if [ "$#" -lt 4 ] || [ "$#" -gt 6 ]; then
    echo "Usage:"
    echo "  $0 <petalinux_path> <project_name> <bsp> <xsa> <mem: pl_ddr> [app: y|n]"
    echo "Env var:"
    echo "  USE_CACHE=<y|n>   Use a shared cache between projects (default: n)"
    echo "  CACHE_DIR=<dir>   Cache directory to use between projects (default: \$HOME/petalinux-cache)"
    echo "  AMD_MIRROR=<url>  AMD server base url, e.g. https://edf.amd.com/sswreleases/rel-v2022"
    echo "                    (default: empty -> keep PetaLinux default urls)"
    exit 1
fi


PETALINUX_PATH="$1"
PROJECT_NAME="$2"
BSP=$(realpath "$3")
XSA=$(realpath "$4")
MEM="${5:-pl_ddr}"
APP="${6:-n}"

SRC_DIR=$(realpath src)

MODULE_NAME=${MODULE_NAME:-vortexdriver}
APP_NAME=${APP_NAME:-vortex-app}

# Petalinux cache and mirror options
USE_CACHE=${USE_CACHE:-n}
CACHE_DIR=${CACHE_DIR:-$HOME/petalinux-cache}
AMD_MIRROR=${AMD_MIRROR:-}

echo "*** Petalinux Build Script ***"
echo "*** Running with arguments: ***"
echo "- Petalinux Path: $PETALINUX_PATH"
echo "- BSP: $BSP"
echo "- XSA: $XSA"
echo "- SRC_DIR: $SRC_DIR"
echo "- MEM: $MEM"
echo "- USE_CACHE: $USE_CACHE (CACHE_DIR: $CACHE_DIR)"
echo "- AMD_MIRROR: ${AMD_MIRROR:-default}"
echo

echo "*** Sourcing Petalinux from Installation Dir..."
set +u   # settings.sh uses undefined variables
source "${PETALINUX_PATH}/settings.sh"
set -u

if [[ -d "$PROJECT_NAME" ]]; then
    echo "Project '$PROJECT_NAME' already exists."
    exit 1
fi
echo

echo "*** Creating Project..."
petalinux-create -t project -n "$PROJECT_NAME" -s "$BSP"
echo "Project created with name: $PROJECT_NAME"
echo

echo "*** Configuring...."
cd "${PROJECT_NAME}"
petalinux-config --get-hw-description "$XSA" --silentconfig
echo

# Shared Cache
if [[ "$USE_CACHE" = "y" ]]; then
    echo "*** Using shared cache: $CACHE_DIR"
    mkdir -p "$CACHE_DIR/downloads" "$CACHE_DIR/sstate-cache"
    cat >> project-spec/meta-user/conf/petalinuxbsp.conf <<EOF

DL_DIR = "$CACHE_DIR/downloads"
SSTATE_DIR = "$CACHE_DIR/sstate-cache"
EOF
else
    echo "*** NO shared cache"
fi

# --- AMD mirror (sstate + source pre-mirror) ---
if [[ -n "$AMD_MIRROR" ]]; then
    echo "*** Using AMD mirror: $AMD_MIRROR"
    CFG=project-spec/configs/config
    sed -i \
        -e "s#^CONFIG_YOCTO_NETWORK_SSTATE_FEEDS_URL=.*#CONFIG_YOCTO_NETWORK_SSTATE_FEEDS_URL=\"${AMD_MIRROR}/aarch64/sstate-cache\"#" \
        -e "s#^CONFIG_PRE_MIRROR_URL=.*#CONFIG_PRE_MIRROR_URL=\"${AMD_MIRROR}/downloads\"#" \
        "$CFG"
    grep -E "^CONFIG_YOCTO_NETWORK_SSTATE_FEEDS_URL|^CONFIG_PRE_MIRROR_URL" "$CFG"
    petalinux-config --silentconfig
else
    echo "*** Default AMD mirror"
fi
echo

echo "*** Creating Vortex Module..."
petalinux-create -t modules --name "${MODULE_NAME}" --enable
echo "Copying module source files in Petalinux Project"
cp "${SRC_DIR}/${MODULE_NAME}.c" "project-spec/meta-user/recipes-modules/${MODULE_NAME}/files/"
echo


if [ "$APP" = "y" ]; then
	echo "*** Creating Vortex App..."
	petalinux-create -t apps --name "${APP_NAME}" --enable
	echo "Copying app source files in Petalinux Project"
	cp "${SRC_DIR}/${APP_NAME}"/*.c "project-spec/meta-user/recipes-apps/${APP_NAME}/files/"
	cp "${SRC_DIR}/${APP_NAME}"/*.h "project-spec/meta-user/recipes-apps/${APP_NAME}/files/"
	cp "${SRC_DIR}/${APP_NAME}/${APP_NAME}.bb" "project-spec/meta-user/recipes-apps/${APP_NAME}/"
	echo
else
	echo "*** NO APP...."
fi


echo "*** Modifying System User DTS..."
cp "${SRC_DIR}/configs/${MEM}.dtsi" "project-spec/meta-user/recipes-bsp/device-tree/files/system-user.dtsi"
echo

echo "*** Building...."
petalinux-build
echo

echo "*** Packaging for Boot..."
cd images/linux
petalinux-package --boot --force --fsbl zynqmp_fsbl.elf --fpga system.bit --pmufw pmufw.elf --atf bl31.elf --u-boot u-boot.elf

echo "*** DONE ***"
