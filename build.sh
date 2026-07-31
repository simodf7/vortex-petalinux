#!/bin/bash 
set -euo pipefail 

if [ "$#" -ne 5 ]; then
    echo "Usage:"
    echo "  $0 <petalinux_path> <project_name> <bsp> <xsa> <src_dir>"
    exit 1
fi


PETALINUX_PATH="$1"
PROJECT_NAME="$2"
BSP=$(realpath "$3")
XSA=$(realpath "$4") 
SRC_DIR=$(realpath "$5") 

MODULE_NAME=${MODULE_NAME:-vortexdriver}
APP_NAME=${APP_NAME:-vortex-app}

echo "*** Petalinux Build Script ***"
echo "*** Running with arguments: ***"
echo "- Petalinux Path: $PETALINUX_PATH"
echo "- BSP: $BSP"
echo "- XSA: $XSA" 
echo "- SRC_DIR: $SRC_DIR" 

echo "*** Sourcing Petalinux from Installation Dir...\n"
source "${PETALINUX_PATH}/settings.sh" 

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

echo "*** Creating Vortex Module..." 
petalinux-create -t modules --name "${MODULE_NAME}" --enable 
echo "Copying module source files in Petalinux Project"
cp "${SRC_DIR}/${MODULE_NAME}.c" "project-spec/meta-user/recipes-modules/${MODULE_NAME}/files/"
echo

echo "*** Creating Vortex App..."
petalinux-create -t apps --name "${APP_NAME}" --enable 
echo "Copying app source files in Petalinux Project"
cp "${SRC_DIR}/${APP_NAME}"/*.c "project-spec/meta-user/recipes-apps/${APP_NAME}/files/"
cp "${SRC_DIR}/${APP_NAME}"/*.h "project-spec/meta-user/recipes-apps/${APP_NAME}/files/"
cp "${SRC_DIR}/${APP_NAME}/${APP_NAME}.bb" "project-spec/meta-user/recipes-apps/${APP_NAME}/"
echo 

echo "*** Modifying System User DTS..."
cp "${SRC_DIR}/system-user.dtsi" "project-spec/meta-user/recipes-bsp/device-tree/files/"
echo

echo "*** Building...."
petalinux-build
echo 

echo "*** Packaging for Boot..."
cd images/linux
petalinux-package --boot --force --fsbl zynqmp_fsbl.elf --fpga system.bit --pmufw pmufw.elf --atf bl31.elf --u-boot u-boot.elf

echo "*** DONE ***"
