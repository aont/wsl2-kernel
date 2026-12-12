# Build and release with GitHub Actions

The [Build and Release WSL2 Kernel workflow](../.github/workflows/build-and-release.yml)
is scheduled daily at 00:00 UTC and selects the latest release from
[Microsoft's WSL 2 kernel repository](https://github.com/microsoft/WSL2-Linux-Kernel/releases).

To build on demand, open **Actions**, select **Build and Release WSL2 Kernel**,
and choose **Run workflow**. Set `kernel_tag` to a Microsoft tag such as
`linux-msft-wsl-6.18.54.1`, or leave it blank to use the latest Microsoft
release.

## What the workflow publishes

1. It reuses the highest `vMAJOR.MINOR.PATCH` tag on the selected commit.
   All three components must be non-negative integers without leading zeros.
   If the commit has no matching tag, it increments the patch number of the
   highest matching tag in the repository. If the repository has no matching
   tags, it starts at `v0.0.1`.
2. It skips the build if the release for that tag already contains both
   uploaded assets with a matching kernel release suffix for the selected
   Microsoft version.
3. When a build is needed, it reuses the cached source tarball for the Microsoft
   tag if available and builds with the base configuration from that source
   tree.
4. It uploads `bzImage-<kernelrelease>` and `modules-<kernelrelease>.vhdx` as
   workflow artifacts and attaches both to the GitHub Release.

See the [README](../README.md#use-a-release) for how to configure WSL 2 with
the published files.
