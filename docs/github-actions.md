# Build and release with GitHub Actions

The [Build and Release WSL2 Kernel workflow](../.github/workflows/build-and-release.yml)
is scheduled daily at 00:00 UTC and selects the latest release from
[Microsoft's WSL 2 kernel repository](https://github.com/microsoft/WSL2-Linux-Kernel/releases).

To build on demand, open **Actions**, select **Build and Release WSL2 Kernel**,
and choose **Run workflow**. Set `kernel_tag` to a Microsoft tag such as
`linux-msft-wsl-6.18.54.1`, or leave it blank to use the latest Microsoft
release.

## What the workflow publishes

1. The workflow resolves the Microsoft kernel version, finds all Git tags on
   the selected commit, and reads every page of the
   [GitHub Releases API](https://docs.github.com/ja/rest/releases/releases#list-releases).
   An API error stops the workflow before the build.
2. It skips the build if any published release tagged on that commit contains
   both `bzImage-<kernelrelease>` and `modules-<kernelrelease>.vhdx` as uploaded
   assets. The two files must share the same `<kernelrelease>`, which must be
   the selected Microsoft version or start with that version followed by `-`.
   An existing release with complete pairs for multiple versions counts as
   published for each of those versions.
3. For an unpublished commit and kernel version, it increments the patch
   number of the highest `vMAJOR.MINOR.PATCH` across the repository's Git tags
   and release tag names, including drafts. All three components must be
   non-negative integers without leading zeros. With no matching version, it
   starts at `v0.0.1`.
4. The workflow builds with the Microsoft source tree's base configuration
   and reuses the cached source tarball when available. After a successful
   build, it uploads both files as workflow artifacts and publishes them in a
   new GitHub Release with a new tag on the selected commit. Each new release
   contains one kernel version, and the same commit can have multiple releases.

See the [README](../README.md#use-a-release) for how to configure WSL 2 with
the published files.
