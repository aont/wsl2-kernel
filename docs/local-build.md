# Build a custom WSL 2 kernel locally

Use an x86-64 Linux environment, such as an Ubuntu WSL 2 distribution, with
enough CPU, memory, and disk space for a kernel build. Run the commands below
from the root of this repository in Bash.

## Install build tools

For Ubuntu 24.04, use the build dependencies from the
[GitHub Actions workflow](../.github/workflows/build-and-release.yml), along with
`curl` to download the source and `file` to inspect the resulting kernel image.

```bash
sudo apt-get update
sudo apt-get install bc bison build-essential cpio curl dwarves e2fsprogs file \
  flex libelf-dev libncurses-dev libssl-dev qemu-utils rsync xz-utils
```

Older Microsoft source tags may use a module packaging script that needs
elevated privileges for loop devices. The build script uses `sudo` for that
packaging step when it is available.

## Download the Microsoft kernel source

This example derives the Microsoft tag from the running WSL 2 kernel. If you
are building on another host or there is no matching tag, uncomment the
version override and use a version from the
[Microsoft WSL 2 kernel tags](https://github.com/microsoft/WSL2-Linux-Kernel/tags).

```bash
kernel_version=$(uname -r)
kernel_version=${kernel_version%%-*}
# kernel_version=6.18.54.1
kernel_tag="linux-msft-wsl-${kernel_version}"
source_dir="WSL2-Linux-Kernel-${kernel_tag}"

curl -fLO "https://github.com/microsoft/WSL2-Linux-Kernel/archive/refs/tags/${kernel_tag}.tar.gz" &&
  tar -xzf "${kernel_tag}.tar.gz"
```

## Choose a base configuration

To reuse the configuration from a running WSL 2 kernel of the same version,
extract it if `/proc/config.gz` is available.

```bash
gzip -dc /proc/config.gz > config.txt
```

To use the selected source tag's default configuration, copy
`Microsoft/config-wsl` to `config.txt`. Some source tags store it under
`arch/x86/configs`. The GitHub Actions workflow checks both locations in this
order.

```bash
if [ -f "${source_dir}/Microsoft/config-wsl" ]; then
  cp "${source_dir}/Microsoft/config-wsl" config.txt
else
  cp "${source_dir}/arch/x86/configs/config-wsl" config.txt
fi
```

If `/proc/config.gz` is unavailable and you have the running kernel's image,
the source tree's `scripts/extract-ikconfig` can recover a configuration
embedded in that image.

## Build the kernel and modules

The [build script](../scripts/build-wsl2-kernel.sh) reads `config.txt` and the
extracted source tree from the working directory. It applies the project's
kernel options and checks them before building.

```bash
./scripts/build-wsl2-kernel.sh -k "${kernel_version}"
```

Set `KBUILD_BUILD_USER` and `KBUILD_BUILD_HOST` before running the script if you
want to customize the `user@host` string in `/proc/version`. For reproducible
builds, the kernel documentation also covers timestamps and paths embedded in
debug information. [Kbuild variables](https://docs.kernel.org/kbuild/kbuild.html#kbuild-build-user-kbuild-build-host),
[reproducible kernel builds](https://docs.kernel.org/kbuild/reproducible-builds.html)

Both outputs are written inside the extracted source directory.

- `arch/x86/boot/bzImage` is the kernel image.
- `modules-<kernelrelease>.vhdx` contains its matching modules.

Use these files in the [WSL setup steps](../README.md#use-a-release).
