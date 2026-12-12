# Custom WSL 2 kernel

This project builds an x86-64 kernel for Windows Subsystem for Linux 2 (WSL 2)
from Microsoft's source. It adds support for features such as XFS, F2FS, and
Android Binder, and packages the kernel and its modules as a matching pair.

## Use a release

You need an x86-64 Windows PC with WSL 2 set up.

1. Download `bzImage-<kernelrelease>` and `modules-<kernelrelease>.vhdx` with the
   same version suffix from the [Releases page](https://github.com/aont/wsl2-kernel/releases).
   Save them in a Windows folder.
2. Create or edit `%UserProfile%\.wslconfig` on Windows. Add these two settings to
   the existing `[wsl2]` section, or create the section if it is missing. Replace
   the example paths with your own, using double backslashes.

   ```ini
   [wsl2]
   kernel=C:\\wsl\\bzImage-6.18.54.1-microsoft-standard-WSL2
   kernelModules=C:\\wsl\\modules-6.18.54.1-microsoft-standard-WSL2.vhdx
   ```

3. Save work in any running WSL distributions, then run `wsl --shutdown` from
   PowerShell. Reopen your distribution and run `uname -r` to see the running
   kernel version.

These settings apply to all WSL 2 distributions. To restore the default kernel,
remove the two settings and restart WSL again.
[Microsoft's WSL configuration reference](https://learn.microsoft.com/en-us/windows/wsl/wsl-config)

## Build and release documentation

- [Build locally](docs/local-build.md) for prerequisites, configuration, and build outputs.
- [GitHub Actions](docs/github-actions.md) for scheduled builds and release publishing.
