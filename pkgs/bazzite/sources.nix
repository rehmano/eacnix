# Pinned Bazzite artifacts. Bazzite takes its kernel and signed kmods from
# Universal Blue's akmods images on ghcr.io: the Open Gaming Collective
# ("ogc") kernel, re-signed by Universal Blue, with the kernel RPMs under
# /kernel-rpms. Bazzite builds two kernel flavours: `ogc` for most images
# (and `-nvidia-open`), and `ogc-lts` for `bazzite-nvidia`, whose proprietary
# NVIDIA modules Universal Blue builds only for the LTS kernel.
#
# Bump each flavour to the kernel of a current Bazzite image (its
# `ostree.linux` label: `bazzite` for ogc, `bazzite-nvidia` for ogc-lts),
# then refresh ./<flavour>/kernel-config and kernel-modules.list (see
# ../vendor-kernel.nix).
#
# Each image has a single layer. It's fetched by its OCI digest, which is
# also its sha256, so the pin is exactly the layer Bazzite's build uses.
# ghcr.io serves public blobs to any bearer token; "QQ==" is the usual
# placeholder. ghcr.io prunes old akmods tags after a few months, so an old
# pin stops being fetchable unless it's already in a Nix store or cache.
let
  layer = repo: digest: {
    url = "https://ghcr.io/v2/ublue-os/${repo}/blobs/sha256:${digest}";
    curlOptsList = [
      "-H"
      "Authorization: Bearer QQ=="
    ];
    sha256 = digest;
  };
in
{
  release = "45";

  # Bazzite stable 45.20261207.0 (ghcr.io/ublue-os/bazzite:stable@sha256:c26449834…).
  ogc = rec {
    flavor = "ogc";
    kernel = rec {
      version = "7.3.6";
      release = "ogc4.1.fc45";
      modDirVersion = "${version}-${release}.x86_64";
      # Vanilla source of the same upstream version, for kernelPackages tools.
      upstream = {
        url = "https://cdn.kernel.org/pub/linux/kernel/v7.x/linux-${version}.tar.xz";
        hash = "sha256-gYPUdadqD6/6ktbNUAr0IfWJ39AwCg8QYLuHXhHUVyM=";
      };
      # ghcr.io/ublue-os/akmods:ogc-45-${modDirVersion}
      # @sha256:9015b1fdce23dc3f712725c0c3cab356cae89729ca073900ed0ed64127fe7cdb
      akmods = layer "akmods" "9015b1fdce23dc3f712725c0c3cab356cae89729ca073900ed0ed64127fe7cdb";
    };

    # Universal Blue's builds of NVIDIA's open kernel modules for this kernel,
    # signed with the same MOK, and NVIDIA's userspace at the exact same
    # version (the driver refuses modules of another version).
    nvidia = rec {
      proprietary = false;
      version = "620.85.02";
      # ghcr.io/ublue-os/akmods-nvidia-open:ogc-45-${kernel.modDirVersion}
      # @sha256:ca293327ea34949167af80371d68bf6d248842ea6e231971fdf59458cd36d649
      akmods = layer "akmods-nvidia-open" "ca293327ea34949167af80371d68bf6d248842ea6e231971fdf59458cd36d649";
      kmod = "kmod-nvidia-${kernel.modDirVersion}-${version}-2.fc45.x86_64.rpm";
      # nixpkgs' nvidiaPackages.mkDriver arguments (nixpkgs' production).
      userspace = {
        inherit version;
        sha256_64bit = "sha256-fk2KHmkMo9S5vVZQ0ZRQuGTvlw600Kizp038uEOV5TQ=";
        settingsSha256 = "sha256-FNI2CPrH4Bwde4lHH4jiR8veuZLkz9mzJqnYfRRkMws=";
        persistencedSha256 = "sha256-VpnStvOPKS7teaUY3enObBuDSaS4F1p71ZyXBV8T8as=";
      };
    };
  };

  # Bazzite stable 45.20261207.0, NVIDIA image
  # (ghcr.io/ublue-os/bazzite-nvidia:stable@sha256:079ecff1e…).
  ogc-lts = rec {
    flavor = "ogc-lts";
    kernel = rec {
      version = "6.18.64";
      release = "ogc1.1.fc45";
      modDirVersion = "${version}-${release}.x86_64";
      upstream = {
        url = "https://cdn.kernel.org/pub/linux/kernel/v6.x/linux-${version}.tar.xz";
        hash = "sha256-Ag1FUQxTmXLm8UxccVZoeNO371b7CCs+CRNPLrqt5WI=";
      };
      # ghcr.io/ublue-os/akmods:ogc-lts-45-${modDirVersion}
      # @sha256:c71b20aaa3499c7c8c5de5cc9519e219353c48c456fc08b932e8e82516af4093
      akmods = layer "akmods" "c71b20aaa3499c7c8c5de5cc9519e219353c48c456fc08b932e8e82516af4093";
    };

    # Universal Blue's builds of NVIDIA's proprietary kernel modules (the 580
    # branch, the last to support Maxwell, Pascal, and Volta), signed with
    # the same MOK, and NVIDIA's userspace at the exact same version.
    nvidia = rec {
      proprietary = true;
      version = "580.196.11";
      # ghcr.io/ublue-os/akmods-nvidia-lts:ogc-lts-45-${kernel.modDirVersion}
      # @sha256:42a554e67596b78f3933de322ce67d66d0952a522a193febd09bdd2410f5ac84
      akmods = layer "akmods-nvidia-lts" "42a554e67596b78f3933de322ce67d66d0952a522a193febd09bdd2410f5ac84";
      kmod = "kmod-nvidia-${kernel.modDirVersion}-${version}-1.fc45.x86_64.rpm";
      # nixpkgs' nvidiaPackages.mkDriver arguments. 580.196.11 has no
      # nvidia-settings/nvidia-persistenced tags (the newest 580.* tags are
      # 580.196.07, nixpkgs' legacy_580), so settings and persistenced come
      # from that version.
      userspace = {
        inherit version;
        settingsVersion = "580.196.07";
        persistencedVersion = "580.196.07";
        sha256_64bit = "sha256-/8mehS0xzA0B0kajU3TI/xgDW0rbMo6tTNBu+HjaxX4=";
        settingsSha256 = "sha256-j7ENxh4VYIirMJSVVs2ei+NQULW5an8s4VQEwhVAqhc=";
        persistencedSha256 = "sha256-s7nI5BlnUwwPVoDjdete6B2wjDcoVgDd0UK9aZBrk00=";
      };
    };
  };
}
