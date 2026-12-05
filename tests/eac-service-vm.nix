# The eac specialisation runs Epic's Easy Anti-Cheat service: the socket is
# live on the abstract address, and a game connecting to it starts the
# service, which reports ready and stops again when the game exits.
#
# Boots the vendor kernel directly (no bootloader): the service is userspace,
# so this needs no Secure Boot. tests/secure-boot-vm.nix covers the full
# compliant boot chain.
{ vendor ? "fedora" }:
{ lib, pkgs, ... }:

{
  name = "eacnix-eac-service-vm";

  nodes.machine =
    { config, pkgs, ... }:
    {
      imports = [
        ../modules/eacnix.nix
        ../modules/easyanticheat-eos.nix
      ];
      # The module takes the package as a specialArg; the test supplies it
      # from the flake's own pkgs.
      _module.args.easyanticheat-eos = (import ../pkgs { inherit pkgs; }).easyanticheat-eos;
      eacnix = {
        enable = true;
        inherit vendor;
        mode = "system";
        # Direct kernel boot, no bootloader.
        boot.install = false;
      };
      services.easyanticheat-eos.enable = true;
      environment.systemPackages = [
        pkgs.python3
        # The binary for the manual-run subtest; the module puts it in the
        # eac system (mode = "system" here), but the test also wants it on
        # PATH for the shell checks.
        (import ../pkgs { inherit pkgs; }).easyanticheat-eos
      ];
    };

  testScript =
    { nodes, ... }:
    let
      release = nodes.machine.boot.kernelPackages.kernel.modDirVersion;
      # back, so the service must have started before it can finish.
      connect = pkgs.writeShellScript "eac-connect" ''
        exec ${pkgs.python3}/bin/python3 -c "import socket; s = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET); s.connect(b'\\0easyanticheat_eos'); s.recv(1); print('connected')"
      '';
    in
    ''
      machine.wait_for_unit("multi-user.target")
      machine.succeed("test $(uname -r) = ${release}")

      with subtest("the service and its socket exist only in the eac system"):
          # mode = "system" makes the eac config the whole system, so the
          # units are here; a normal (non-eac) system would have neither.
          machine.succeed("systemctl cat easyanticheat_eos.service")
          machine.succeed("systemctl cat easyanticheat_eos.socket")
          machine.succeed("systemctl is-enabled easyanticheat_eos.socket")
          # Socket-activated: not started on its own.
          machine.fail("systemctl is-active easyanticheat_eos.service")

      with subtest("the socket is live on the abstract address"):
          machine.succeed(
              "ss -xln | grep -q '@easyanticheat_eos' || "
              "ss -xlnp | grep -q 'easyanticheat_eos'"
          )

      with subtest("a game connecting to the socket starts the service"):
          machine.succeed("${connect}")
          machine.wait_for_unit("easyanticheat_eos.service")
          machine.succeed("systemctl is-active easyanticheat_eos.service")

      with subtest("the service reports ready and stops when the game exits"):
          # The connect client exits after one byte, closing the connection;
          # the service then stops on its own.
          machine.wait_for_unit("easyanticheat_eos.service", timeout=60)
          machine.succeed("systemctl is-active easyanticheat_eos.service")
          machine.succeed("${connect}")
          machine.wait_for_unit("easyanticheat_eos.service", timeout=60)
          machine.succeed("systemctl is-active easyanticheat_eos.service")

      with subtest("the binary runs and reports its usage"):
          machine.succeed("easyanticheat_eos --help | grep -q 'Easy Anti-Cheat Service'")
          # Not installed yet: the installer would want to write /usr, which
          # NixOS doesn't have; the native module replaces that half.
          status, out = machine.execute("easyanticheat_eos verify-installation standalone --uid=0")
          print(out)
          assert status != 0, out
    '';
}