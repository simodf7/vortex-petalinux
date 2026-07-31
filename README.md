# vortex-petalinux
This repository contains everything needed to boot Petalinux on Zynq ZCU102 with support for Vortex GPGPU. 

- `build.sh` - Main script: creates the project, configures it, adds the module and the app, patches the device tree, builds, packages the boot image
- `src/vortexdriver.c` - Vortex Driver source
- `src/vortex-app/` - Vortex userspace app
  - `vortex-app.c`- Userspace main file 
  - `blinky.h`- header file containing binary and binary length of the kernel "blinky"
  - `vortex-app.bb` - bitbake recipe (to include blinky.h as an additional file)
- `src/system-user.dtsi` - device tree overlay to change compatible property for the BRAM, DCR and VX-CONSOLE nodes
## Dependencies 

### Petalinux 2022.2
First, install the Petalinux Tool: 
1. Download the Petalinux Installer from [here](amd.com/en/support/downloads/adaptive-socs-and-fpgas/embedded-software.html)
2. Run the installer
```bash
chmod 755 ./petalinux-v<petalinux-version>-final-installer.run
./petalinux-v<petalinux-version>-final-installer.run
```

### Board Support Package 
- Download the Board Support Package for ZCU102 (Version 2022.2) [here](amd.com/en/support/downloads/adaptive-socs-and-fpgas/embedded-software.html)

### XSA file 
1. Clone the repo at this link: [github.com/simodf7/vortex](https://github.com/simodf7/vortex/)
2. Change to branch <code>console</code> 
3. Follow the instructions in <code>README.md</code> 
4. Run <code>make hardware</code> in <code>vortex/build/hw/syn/xilinx/console</code> 

## Instructions 
```bash
./build.sh <petalinux_path> <project_name> <bsp_file> <xsa_file> <src_dir>
```

Example:

```bash
./build.sh /home/user/petalinux my_project ./my_board.bsp ./my_design.xsa ./src
```

`src_dir` should point to the `src/` folder in this repo (or wherever you keep the module/app sources).

## Notes

| Tool | Version |
| --- | ----------- |
| <code>Petalinux</code> | <code>2022.2</code> |
| <code>Kernel</code> | <code>5.15</code> |

- BSP and XSA files are not included in this repo 
- If the build fails halfway, delete the partially-created `<project_name>` folder before re-running.

