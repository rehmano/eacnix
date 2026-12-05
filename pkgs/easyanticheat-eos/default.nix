{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  systemdMinimal,
  libgcc,
}:

# Epic's Easy Anti-Cheat (Epic Online Services) Linux v2 service, fetched from
# Epic's own CDN: one stripped x86-64 PIE that is BOTH the distro installer
# and the socket-activated service. On NixOS only the service half runs — the
# units are declared natively in the module; the installer's writes to
# /usr/local/bin and /usr/lib/systemd/system can't work here and are never
# invoked.
stdenv.mkDerivation (finalAttrs: {
  pname = "easyanticheat-eos";
  # Stripped binary, no embedded version; the date marks the fetch, the hash
  # below is the actual pin.
  version = "0-unstable-2026-12-03";

  src = fetchurl {
    url = "https://modules-cdn.eac-prod.on.epicgames.com/service/linux_x64/easyanticheat_eos_setup";
    # Checked 2026-12-03: byte-identical to the reverse-engineered copy.
    # Epic's endpoint is a live CDN and may republish; if the hash stops
    # matching, refresh it with:
    #   nix store prefetch-file \
    #     'https://modules-cdn.eac-prod.on.epicgames.com/service/linux_x64/easyanticheat_eos_setup'
    hash = "sha256-98oWSxibiBl+2KcEG65UMQ9R2FntJoU8g3A+G+jUWAw=";
  };

  dontUnpack = true;

  nativeBuildInputs = [ autoPatchelfHook ];
  buildInputs = [
    # getLib pins output selection to the one holding libsystemd.so.0 (stdenv
    # would otherwise prefer `dev`, which has no runtime libs).
    (lib.getLib systemdMinimal)
    libgcc
  ];

  installPhase = ''
    runHook preInstall
    install -Dm555 $src $out/bin/easyanticheat_eos
    runHook postInstall
  '';

  meta = {
    description = "Easy Anti-Cheat (Epic Online Services) Linux v2 service";
    homepage = "https://easy.ac";
    # Proprietary; fetched at build time, never committed to the repo.
    license = lib.licenses.unfree;
    mainProgram = "easyanticheat_eos";
    platforms = [ "x86_64-linux" ];
  };
})
