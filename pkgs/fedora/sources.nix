# Pinned Fedora artifacts. Bump kernel, grub and shim together, from the same
# release, and refresh ./kernel-config from the new kernel-core RPM.
let
  koji = "https://kojipkgs.fedoraproject.org/packages";
in
{
  release = "fc45";

  kernel = rec {
    version = "7.3.7";
    release = "300.fc45";
    modDirVersion = "${version}-${release}.x86_64";
    # Vanilla source of the same upstream version. Userspace tools in
    # kernelPackages (turbostat, cpupower, perf, ...) build from `kernel.src`;
    # Fedora's patches don't matter to them, and the kernel itself never
    # builds from this.
    upstream = {
      url = "https://cdn.kernel.org/pub/linux/kernel/v${builtins.head (builtins.splitVersion version)}.x/linux-${version}.tar.xz";
      # Refreshed 2026-12-15: kernel.org's 7.3.7 tarball no longer matches
      # the pin it was bumped with; nix's fetched-file hash and
      # sha256sums.asc agree on the current one.
      hash = "sha256-xMu5DBL5DVnkkyC5qwtee33gwV3Vbt5bwMgboWsw5Z0=";
    };
    rpms = {
      core = {
        url = "${koji}/kernel/${version}/${release}/x86_64/kernel-core-${modDirVersion}.rpm";
        hash = "sha256-lCTNdsIw1oXH5atgOsvJ+XQNOlVzJn0cXIjNlFAiYxE=";
      };
      modules-core = {
        url = "${koji}/kernel/${version}/${release}/x86_64/kernel-modules-core-${modDirVersion}.rpm";
        hash = "sha256-xp8nWVzofyqVHiRyzmCX5LNaS6ExOsOCujl0LT14L4Y=";
      };
      modules = {
        url = "${koji}/kernel/${version}/${release}/x86_64/kernel-modules-${modDirVersion}.rpm";
        hash = "sha256-4MZPlaYOCQ9yzpv8Mc7T343ZZgn7xMh7XjAx/eNOruM=";
      };
    };
  };

  grub = rec {
    version = "2.12";
    release = "81.fc45";
    rpm = {
      url = "${koji}/grub2/${version}/${release}/x86_64/grub2-efi-x64-${version}-${release}.x86_64.rpm";
      hash = "sha256-MNK3sowzjbOcunL4gRLe/NMrz/n18c5FT8FCA2hZnp0=";
    };
  };

  shim = rec {
    version = "16.1";
    release = "7";
    rpm = {
      url = "${koji}/shim/${version}/${release}/x86_64/shim-x64-${version}-${release}.x86_64.rpm";
      hash = "sha256-ChGfNIjl2ifKVcGGTujhMa+l7PJ2iThboJuAXrAN1gg=";
    };
  };
}
