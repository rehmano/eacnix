# Easy Anti-Cheat (Epic Online Services) Linux v2 service, declared natively
# so it exists only in the eac boot. The package is Epic's own binary, fetched
# at build time (see pkgs/easyanticheat-eos); this module declares the
# socket-activated service the game connects to.
#
# The units are merged into the `eac` specialisation when eacnix is enabled, so
# they exist only in the compliant boot. Hosts without eacnix are unaffected.
#
# After switching, authorize your user once:
#   sudo easyanticheat_eos authorizeuser --uid=<your uid>
{
  config,
  lib,
  pkgs,
  # The package lives in this flake's pkgs, not nixpkgs; the flake passes it
  # in as a specialArg. Falls back to a nixpkgs package of the same name.
  easyanticheat-eos ? pkgs.easyanticheat-eos,
  ...
}:

let
  cfg = config.services.easyanticheat-eos;
  eacnixEnabled = config.eacnix.enable or false;
  # In mode = "system" the eac config IS the whole system, so the units go
  # at the top level; in mode = "specialisation" they go into the eac
  # specialisation, which is the only place they make sense.
  eacnixMode = config.eacnix.mode or "specialisation";
  # The systemd units, as the `systemd` subtree (services + sockets).
  eacUnits = {
    sockets.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services) - starts the anti-cheat service when a protected game launches";
      documentation = [ "https://easy.ac" ];
      # Abstract socket, verbatim from the embedded unit. NixOS has no
      # listenSequentialPacket option, so this rides the generic [Socket]
      # passthrough.
      socketConfig.ListenSequentialPacket = "@easyanticheat_eos";
      # Upstream enables the socket via the installer and keeps it alive with
      # a sockets.target drop-in (Upholds=); NixOS equivalents:
      wantedBy = [ "sockets.target" ];
      upheldBy = [ "sockets.target" ];
    };

    services.easyanticheat_eos = {
      description = "Easy Anti-Cheat (Epic Online Services)";
      documentation = [ "https://easy.ac" ];
      requires = [ "easyanticheat_eos.socket" ];
      # Socket-activated only: no wantedBy — a game connecting to
      # @easyanticheat_eos is the sole trigger.
      startLimitIntervalSec = 10;
      startLimitBurst = 20;
      environment.EAC_MODE_SERVICE = "1";
      serviceConfig = {
        ExecStart = lib.getExe package;
        Type = "notify";
        NotifyAccess = "main";
        NonBlocking = true;
        TimeoutStartSec = 10;
        # /var/lib/easyanticheat_eos (authorizedusers/<uid> state), created
        # root-owned at service start.
        StateDirectory = "easyanticheat_eos";
      };
    };
  };
  package = cfg.package;
in
{
  options.services.easyanticheat-eos = {
    enable = lib.mkEnableOption "the Easy Anti-Cheat (Epic Online Services) service";

    package = lib.mkOption {
      type = lib.types.package;
      default = easyanticheat-eos;
      defaultText = lib.literalExpression "easyanticheat-eos";
      description = "The package providing the easyanticheat_eos binary.";
    };
  };

  config = lib.mkIf cfg.enable {
    # The service only makes sense on the eac boot: it runs under the
    # vendor-signed kernel EAC requires. In mode = "system" the eac config
    # is the whole system, so the units go at the top level; otherwise they
    # merge into the eac specialisation, which is the only place they make
    # sense. Without eacnix, only the binary is provided for manual runs.
    systemd = lib.mkIf (eacnixEnabled && eacnixMode == "system") eacUnits;

    specialisation.eac.configuration = lib.mkIf (eacnixEnabled && eacnixMode == "specialisation") {
      environment.systemPackages = [ package ];
      systemd = eacUnits;
    };

    environment.systemPackages = lib.mkIf (!eacnixEnabled) [ package ];
  };
}
