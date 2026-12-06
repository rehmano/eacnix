# Easy Anti-Cheat (Epic Online Services) Linux v2 service, installed by the
# game itself instead of packaged here.
#
# On first launch of a protected game, Epic's setup reruns on the host
# (steam-runtime-launch-client --host), asks for pkexec, and writes
# /usr/local/bin/easyanticheat_eos plus its socket/service units and a
# sockets.target.d drop-in into /usr/lib/systemd/system. That directory is
# already on NixOS's unit search path. The setup fails with exit code 4 only
# because those two directories don't exist on NixOS; creating them is
# enough. It then adds the user's uid under
# /var/lib/easyanticheat_eos/authorizedusers/ on its own — no authorizeuser
# step.
#
# The binary needs libsystemd.so.0, so nix-ld must expose it (see
# nix-ld-libraries below). Epic's binary updates itself, so there is no
# pinned hash to keep up with. The tradeoff is that the binary sits outside
# Nix, and NixOS rollbacks don't remove it. Uninstall:
#   sudo /usr/local/bin/easyanticheat_eos uninstall standalone
# The setup logs to ~/.cache/com.epicgames.easyanticheat/service.log.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.easyanticheat-eos;
  eacnixEnabled = config.eacnix.enable or false;
  # In mode = "system" the eac config IS the whole system; otherwise the eac
  # specialisation is the only place these make sense.
  eacnixMode = config.eacnix.mode or "specialisation";
  # The directories Epic's setup writes its binary and units into. Created
  # root-owned and empty; the setup fills them on first launch.
  setupDirs = [
    "/usr/local/bin"
    "/usr/lib/systemd/system"
  ];
in
{
  options.services.easyanticheat-eos = {
    enable = lib.mkEnableOption "the Easy Anti-Cheat (Epic Online Services) service, installed by the game";

    nix-ld-libraries = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ pkgs.systemdMinimal ];
      defaultText = lib.literalExpression "[ pkgs.systemdMinimal ]";
      description = ''
        Libraries added to nix-ld's search path so Epic's
        easyanticheat_eos binary (installed outside the Nix store by the
        game's own setup) can resolve its dynamic dependencies. The binary
        needs libsystemd.so.0, which systemdMinimal provides.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    # The directories the game's setup installs into. Without them the setup
    # fails with exit code 4 and the service never appears.
    systemd.tmpfiles.rules = map (d: "d ${d} 0755 root root -") setupDirs;

    # nix-ld must be enabled for the out-of-store binary to run. The
    # libraries option gives it libsystemd.so.0.
    programs.nix-ld = {
      enable = lib.mkDefault true;
      libraries = cfg.nix-ld-libraries;
    };

    # The service only makes sense on the eac boot: it runs under the
    # vendor-signed kernel EAC requires.
    specialisation.eac.configuration = lib.mkIf (eacnixEnabled && eacnixMode == "specialisation") {
      systemd.tmpfiles.rules = map (d: "d ${d} 0755 root root -") setupDirs;
      programs.nix-ld.libraries = cfg.nix-ld-libraries;
    };
  };
}
