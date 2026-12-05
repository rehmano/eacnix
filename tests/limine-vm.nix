# eacnix next to limine. Limine regenerates its whole menu, specialisations
# included, in <ESP>/limine/limine.conf on every install; eacnix's install
# hook (boot.loader.limine.extraInstallCommands) runs right after and strips
# the eac specialisation's entries again.
#
#   1. First boot, Secure Boot off: limine's normal NixOS. eacnix has
#      installed its path from limine's install hook and removed limine's
#      menu entries for the eac specialisation.
#   2. The host enrolls a generated PK plus Microsoft's KEK and db, and turns
#      Secure Boot on.
#   3. Second boot, through BootNext: firmware -> Fedora shim -> grub ->
#      kernel on the same firmware.
#
# The normal entry is unsigned limine, which step 2's firmware refuses; only
# the eac path (shim -> grub) is compliant, like every other eacnix test.
{ lib, pkgs, ... }:

{
  name = "eacnix-limine-vm";

  nodes.machine =
    { config, pkgs, ... }:
    {
      imports = [ ../modules/eacnix.nix ];
      eacnix = {
        enable = true;
        vendor = "fedora";
        boot.addToBootOrder = true;
      };

      virtualisation = {
        useBootLoader = true;
        useEFIBoot = true;
        tpm.enable = true;
        memorySize = 2048;
      };

      boot.loader.limine.enable = true;
      boot.loader.efi.canTouchEfiVariables = true;

      environment.systemPackages = [
        pkgs.tpm2-tools
        pkgs.efibootmgr
      ];

      # A locally built (unsigned) module: the normal system keeps it, the
      # eac system leaves it out with a warning instead of failing.
      boot.extraModulePackages = [ config.boot.kernelPackages.xpadneo ];
    };

  testScript =
    { nodes, ... }:
    let
      release = nodes.machine.system.build.eacnix.kernel.modDirVersion;
    in
    ''
      import glob
      import json
      import os
      import subprocess

      def check_statuses():
          """eacnix-check's verdicts, by check id."""
          status, out = machine.execute("eacnix-check --json")
          print(out)
          return status, {x["id"]: x["status"] for x in json.loads(out)}

      with subtest("first boot is limine's normal NixOS"):
          machine.wait_for_unit("multi-user.target")
          machine.fail("uname -r | grep -q fc45")
          machine.succeed("bootctl status 2>/dev/null | grep -q 'Secure Boot: disabled'")

      with subtest("eacnix installed its path from limine's install hook"):
          machine.succeed("test -e /boot/EFI/eacnix/shimx64.efi")
          machine.succeed("ls /boot/EFI/eacnix/entries/nixos-eac-generation-1.conf")

      with subtest("limine lists the normal system but not the eac specialisation"):
          conf = machine.succeed("cat /boot/limine/limine.conf")
          print(conf)
          assert "specialisation/eac" not in conf, "the eac specialisation is still in limine's menu"

      with subtest("eacnix-check reports the normal boot is not the eac path"):
          # First boot is limine's normal NixOS, Secure Boot off: every
          # eac-path requirement fails, plus the VM's missing IOMMU.
          status, results = check_statuses()
          assert status == 1, status
          failed = sorted(k for k, v in results.items() if v == "fail")
          assert failed == [
              "boot-path",
              "iommu",
              "kexec",
              "lockdown",
              "measured-chain",
              "secure-boot",
              "signed-kernel",
          ], failed


      with subtest("enroll Microsoft's keys and turn Secure Boot on"):
          (vars_file,) = glob.glob(os.path.join(machine.state_dir, "*-efi-vars.fd"))
          subprocess.run(
              [
                  "${lib.getExe' pkgs.python3Packages.virt-firmware "virt-fw-vars"}",
                  "--input", vars_file, "--output", vars_file + ".sb",
                  "--enroll-generate", "eacnix test PK",
                  "--microsoft-kek", "all", "--microsoft-db", "all",
                  "--sb",
              ],
              check=True,
          )
          os.replace(vars_file + ".sb", vars_file)

      with subtest("the eac path boots through Fedora's shim on the same firmware"):
          machine.succeed("eacnix-boot next")
          machine.shutdown()
          machine.start()
          machine.wait_for_unit("multi-user.target")
          machine.succeed("test $(uname -r) = ${release}")
          machine.succeed("grep -q 'BOOT_IMAGE=.*/EFI/eacnix/kernels/' /proc/cmdline")
          status, results = check_statuses()
          expected = {k: "pass" for k in results} | {"iommu": "fail"}
          assert results == expected, results

      with subtest("the eac system leaves out the unsigned module the normal system has"):
          machine.fail("modinfo hid_xpadneo")
          machine.succeed("find -L /nix/var/nix/profiles/system/kernel-modules/lib/modules -name 'hid-xpadneo.ko*' | grep -q .")
    '';
}
