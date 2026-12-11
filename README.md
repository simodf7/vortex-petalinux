# vortex-petalinux

PetaLinux flow to run the **Vortex GPGPU** on the **AMD ZCU102**, controlled by
the ARM Cortex-A53 of the Processing System running Linux.

The repository builds a PetaLinux image that contains:

- the **Vortex kernel driver** (`vortexdriver`), loaded at boot;
- a **device tree overlay** for the selected global memory scheme;

It targets the **Vortex Subsystem** (Vortex + DCR IP + Vortex Console) built
with the ZCU102 flow of the Vortex repository, with any of the three global
memory schemes: **BRAM**, **PL DDR** or **PS DDR**.

---

## Contents

```
vortex-petalinux/
├── build.sh              # Creates, configures, builds and packages the PetaLinux project
├── sd_load.sh            # Partitions, formats and programs an SD card with the boot files and rootfs
└── src/
    ├── vortexdriver.c    # Vortex kernel driver
    ├── configs/          # Device tree overlays (system-user.dtsi), one per global memory scheme
    │   ├── bram.dtsi
    │   ├── pl_ddr.dtsi
    │   └── ps_ddr.dtsi
    └── vortex-app/       # Optional userspace demo app
        ├── vortex-app.c  # Main file
        ├── blinky.h      # Binary of the "blinky" kernel and its length
        └── vortex-app.bb # Bitbake recipe (adds blinky.h as an additional file)
```

### The driver

The probe function matches two device tree nodes:

| `compatible`            | Node | What the driver takes from it |
|-------------------------|------|-------------------------------|
| `xlnx,vortex-subsystem` | Vortex Subsystem | Its `reg` property has two regions: the Vortex Console and the DCR registers. |
| `xlnx,vortex-mem`       | Global memory    | The memory window used by `read` / `write`. |

### Device tree overlays

PetaLinux generates the PL device tree from the `.xsa`. The overlay in
`src/configs/<mem>.dtsi` is copied as `system-user.dtsi` and sets the
`compatible` properties above:

| Scheme   | Memory node                                   | Notes |
|----------|-----------------------------------------------|-------|
| `bram`   | `&axi_bram_ctrl`                              | — |
| `pl_ddr` | `&ddr4` (MIG)                                 | — |
| `ps_ddr` | new node `vortex@800000000` (512 MB)          | The same window is declared in `reserved-memory` with `no-map`, so Linux never uses it. |

---

## Dependencies

| Tool      | Version |
|-----------|---------|
| PetaLinux | 2022.2  |
| Kernel    | 5.15    |

### PetaLinux 2022.2

1. Download the PetaLinux installer from the
   [AMD website](https://www.amd.com/en/support/downloads/adaptive-socs-and-fpgas/embedded-software.html).
2. Make it executable and run it:

```bash
chmod 755 ./petalinux-v2022.2-final-installer.run
./petalinux-v2022.2-final-installer.run
```

### Board Support Package

Download the **ZCU102 BSP (2022.2)** from the
[AMD website](https://www.amd.com/en/support/downloads/adaptive-socs-and-fpgas/embedded-software.html).

### Hardware (XSA)

The `.xsa` is generated with the ZCU102 flow of the Vortex repository
(branch `simply-v`):

```bash
git clone -b simply-v https://github.com/simodf7/vortex.git
cd vortex
mkdir -p build && cd build
../configure --xlen=64 --tooldir=$HOME/tools
cd hw/syn/xilinx/zcu102

make hardware CONFIG=<bram|plddr|psddr>
```

See `hw/syn/xilinx/zcu102/README.md` in the Vortex repository for details.
The `.xsa` is written in the `<CONFIG>/` directory.

> The global memory scheme of the `.xsa` and the one passed to `build.sh`
> **must be the same**.

---

## Build

```bash
./build.sh <petalinux_path> <project_name> <bsp_file> <xsa_file> [mem] [app]
```

| Argument         | Description |
|------------------|-------------|
| `petalinux_path` | PetaLinux installation directory. |
| `project_name`   | Name of the project to create (it must not exist). |
| `bsp_file`       | ZCU102 BSP. |
| `xsa_file`       | Hardware platform exported from Vivado. |
| `mem`            | Global memory scheme: `bram`, `pl_ddr` or `ps_ddr` (default: `pl_ddr`). Selects `src/configs/<mem>.dtsi`. |
| `app`            | `y` to include the demo app `vortex-app` (default: `n`). |

Optional environment variables:

| Variable     | Description |
|--------------|-------------|
| `USE_CACHE=y`  | Shares the download and sstate caches between projects (much faster rebuilds). |
| `CACHE_DIR`    | Cache directory (default: `$HOME/petalinux-cache`). |
| `AMD_MIRROR`   | Base URL of an AMD mirror for sstate and downloads, e.g. `https://edf.amd.com/sswreleases/rel-v2022`. |

Example:

```bash
USE_CACHE=y ./build.sh \
    /home/user/petalinux \
    vortex_bram \
    ./xilinx-zcu102-v2022.2-final.bsp \
    ./design_1_wrapper.xsa \
    bram y
```

The script:

1. creates the project from the BSP and imports the `.xsa`;
2. configures the optional cache and mirror;
3. creates the `vortexdriver` module (enabled at boot) and, if requested, the
   `vortex-app` application;
4. copies the overlay of the selected scheme as `system-user.dtsi`;
5. runs `petalinux-build` and packages `BOOT.BIN` (FSBL, bitstream, PMUFW, ATF,
   U-Boot).

The output files are in `<project_name>/images/linux/`:
`BOOT.BIN`, `boot.scr`, `image.ub`, `rootfs.tar.gz`.

---

## Preparing the SD card

```bash
./sd_load.sh <device> <images_directory>
```

Example:

```bash
./sd_load.sh /dev/sdb ./vortex_bram/images/linux
```

- `<device>` is the SD card device (**not** a partition such as `/dev/sdb1`);
- `<images_directory>` contains `BOOT.BIN`, `boot.scr`, `image.ub` and
  `rootfs.tar.gz`.

The script unmounts the device, creates a **512 MB FAT32** boot partition and an
**ext4** root partition with the remaining space, copies the boot files,
extracts the root filesystem and safely unmounts the card.

> **Warning:** the script completely repartitions and formats the selected
> device. Check the device name with `lsblk` before running it.

---

## Booting the ZCU102

1. Insert the SD card into the ZCU102.
2. Set the boot mode switches **SW6** to boot from the SD card:

   | Switch 1 | Switch 2 | Switch 3 | Switch 4 |
   |----------|----------|----------|----------|
   | ON       | OFF      | OFF      | OFF      |

3. Connect the host PC to the **J83 USB-UART** connector. Open two serial
   terminals at 115200 baud:

   | Device         | Use |
   |----------------|-----|
   | `/dev/ttyUSB0` | Boot messages and Linux console |
   | `/dev/ttyUSB2` | Output of the Vortex Console (kernel prints) |

   ```bash
   minicom -D /dev/ttyUSB0 -b 115200
   minicom -D /dev/ttyUSB2 -b 115200
   ```

4. Power on the board and wait for the login prompt on `/dev/ttyUSB0`.
5. Log in and check that the driver has been loaded and the device created:

   ```bash
   lsmod | grep vortexdriver
   ls -l /dev/vortex
   ```

---

## Running Vortex applications

### Vortex regression tests (runtime `soc` backend)

The Vortex runtime and tests are built in the Vortex repository, with the same
configuration used for the hardware:

```bash
cd vortex/build/hw/syn/xilinx/zcu102
make host-dev KERNEL=vecadd CONFIG=<bram|plddr|psddr>
```

The `host-dev/` directory contains the test executable, `kernel.vxbin` and
`libvortex-soc.so`. Copy it to the board (for example with `scp`, or onto the
root partition of the SD card) and run:

```bash
cd host-dev
sudo LD_LIBRARY_PATH=. ./vecadd
```

## Notes

- BSP and XSA files are not included in this repository.
- If the build fails halfway, delete the partially created `<project_name>`
  directory before running `build.sh` again.
