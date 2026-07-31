# vortex-petalinux
This repository contains everything needed to boot Petalinux on Zynq ZCU102 with support for Vortex GPGPU. 

- `build.sh` - Main script: creates the project, configures it, adds the module and the app, patches the device tree, builds, packages the boot image
- `sd_load.sh` - Utility script that partitions, formats and programs an SD card with the generated boot files and root filesystem.
- `src/vortexdriver.c` - Vortex Driver source
- `src/vortex-app/` - Vortex userspace app
  - `vortex-app.c`- Userspace main file 
  - `blinky.h`- header file containing binary and binary length of the kernel "blinky"
  - `vortex-app.bb` - bitbake recipe (to include blinky.h as an additional file)
- `src/system-user.dtsi` - device tree overlay to change compatible property for the BRAM, DCR and VX-CONSOLE nodes

## Dependencies 

### Petalinux 2022.2
Install the Petalinux Tool: 
1. Download the Petalinux Installer from [AMD website](amd.com/en/support/downloads/adaptive-socs-and-fpgas/embedded-software.html)
2. Make the installer executable and run it
```bash
chmod 755 ./petalinux-v<petalinux-version>-final-installer.run
./petalinux-v<petalinux-version>-final-installer.run
```

### Board Support Package 
- Download the **ZCU102 Board Support Package (2022.2)** from [AMD website](amd.com/en/support/downloads/adaptive-socs-and-fpgas/embedded-software.html)

### Hardware (XSA)

1. Clone the Vortex repository:

```bash
git clone https://github.com/simodf7/vortex.git
```

2. Switch to the `console` branch.

```bash
git checkout console
```

3. Follow the instructions in the Vortex repository.

4. Build the hardware platform:

```bash
cd vortex/build/hw/syn/xilinx/console
make hardware
```
At the end of the procedure, `.xsa` file will be generated. 

## Build 
Run:

```bash
./build.sh <petalinux_path> <project_name> <bsp_file> <xsa_file>
```

Example:

```bash
./build.sh \
    /home/user/petalinux \
    my_project \
    ./zcu102.bsp \
    ./console.xsa
```

where:

* `petalinux_path` is the PetaLinux installation directory.
* `project_name` is the name of the project to create.
* `bsp_file` is the ZCU102 BSP.
* `xsa_file` is the hardware platform exported from Vivado.

After the build completes, the generated files are located under:

```text
<project_name>/images/linux/
```

In particular:

* `BOOT.bin`
* `boot.scr`
* `image.ub`
* `rootfs.tar.gz`

## Preparing the SD Card

The repository provides the `sd_load.sh` utility to automatically prepare a bootable SD card.
The script performs the following steps:

1. Unmounts any mounted partitions.
2. Creates a DOS partition table.
3. Creates:
   * a **512 MB FAT32** boot partition;
   * an **ext4** root filesystem partition using the remaining space.
4. Formats both partitions.
5. Copies:
   * `BOOT.bin`
   * `boot.scr`
   * `image.ub`
6. Extracts `rootfs.tar.gz` onto the root filesystem partition.
7. Synchronizes and safely unmounts the SD card.

## Usage

```bash
./sd_load.sh <device> <images_directory>
```

Example:

```bash
./sd_load.sh /dev/sdb ./my_project/images/linux
```
where:

* `/dev/sdb` is the SD card device (**not** a partition such as `/dev/sdb1`);
* `images_directory` is the Petalinux directory containing:
  * `BOOT.bin`
  * `boot.scr`
  * `image.ub`
  * `rootfs.tar.gz`

> **Warning:** The script completely repartitions and formats the selected device. Verify the correct device with `lsblk` before running it.

## Notes

| Tool | Version |
| --- | ----------- |
| <code>Petalinux</code> | <code>2022.2</code> |
| <code>Kernel</code> | <code>5.15</code> |

- BSP and XSA files are not included in this repo 
- If the build fails halfway, delete the partially-created `<project_name>` folder before re-running.

