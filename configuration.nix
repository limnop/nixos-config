{ lib, pkgs, modulesPath, wowtype, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    ./desktop.nix
    # Everything Rikka's Settings and Packages apps write. Keep this import: the
    # apps rewrite these files instead of asking you to edit configuration.nix.
    ./rikka
  ];

  system.stateVersion = "26.05";
  networking = {
    hostName = lib.mkDefault "nixos";
    networkmanager.enable = true;
  };
  time.timeZone = lib.mkDefault "Asia/Shanghai";
  i18n.defaultLocale = lib.mkDefault "zh_CN.UTF-8";
  console.keyMap = "us";

  boot = {
    initrd.availableKernelModules = [ "xhci_pci" "nvme" "ahci" "uas" "usb_storage" "sd_mod" ];
    kernelModules = [ "kvm-intel" "tun" ];
    loader.efi = {
      efiSysMountPoint = "/boot/efi";
      canTouchEfiVariables = false;
    };
    loader.grub = {
      enable = true;
      efiSupport = true;
      mirroredBoots = [{
        devices = [ "nodev" ];
        path = "/boot";
        efiSysMountPoint = "/boot/efi";
        efiBootloaderId = "NixOS-NVMe";
      }];
      extraEntries = ''
        menuentry 'Arch Linux (GRUB)' {
          insmod part_gpt
          insmod fat
          search --no-floppy --fs-uuid --set=root 9D71-6506
          chainloader /EFI/GRUB/grubx64.efi
        }
        menuentry 'Windows Boot Manager' {
          insmod part_gpt
          insmod fat
          search --no-floppy --fs-uuid --set=root 3754-C234
          chainloader /EFI/Microsoft/Boot/bootmgfw.efi
        }
      '';
    };
  };

  environment.etc."nixos-arch-grub-entry".text = ''
    menuentry 'NixOS (GRUB)' --id nixos-nvme {
      insmod part_gpt
      insmod fat
      search --no-floppy --fs-uuid --set=root 9D71-6506
      chainloader /EFI/NixOS-NVMe/grubx64.efi
    }
  '';

  fileSystems = {
    "/" = {
      device = "/dev/disk/by-partuuid/f919b9c9-56fb-4387-9e01-393f114e175d";
      fsType = "ext4";
    };
    "/boot/efi" = {
      device = "/dev/disk/by-partuuid/d6beb4f3-a7c3-43ef-86c0-7a51a664c131";
      fsType = "vfat";
      options = [ "umask=0077" ];
    };
    "/home" = {
      device = "/dev/disk/by-partuuid/d07c6f4b-b8c7-4306-9695-fbeedfb4ef93";
      fsType = "ext4";
    };
  };
  hardware.enableRedistributableFirmware = true;
  hardware.cpu.intel.updateMicrocode = true;

  users = {
    mutableUsers = false;
    groups.limnon.gid = 1000;
    users = {
      root.hashedPasswordFile = "/var/lib/nixos-secrets/login-password.hash";
      limnon = {
        isNormalUser = true;
        uid = 1000;
        group = "limnon";
        home = "/home/limnon";
        extraGroups = [ "wheel" "networkmanager" "audio" "video" "render" "input" "kvm" ];
        hashedPasswordFile = "/var/lib/nixos-secrets/login-password.hash";
      };
    };
  };
  security.sudo.wheelNeedsPassword = true;

  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    sandbox = false;
    substituters = lib.mkForce [ "https://mirrors.ustc.edu.cn/nix-channels/store" ];
  };
  nix.channel.enable = false;
  nixpkgs.config.allowUnfree = true;
  # Keep both locked source trees in the system closure for offline rebuilds.
  environment.etc."nixos-inputs/nixpkgs".source = pkgs.path;
  environment.etc."nixos-inputs/wowtype".source = wowtype.outPath;

  programs.clash-verge = {
    enable = true;
    serviceMode = true;
    group = "limnon";
  };

  i18n.inputMethod = {
    enable = true;
    type = "fcitx5";
    fcitx5.addons = [ wowtype.packages.${pkgs.stdenv.hostPlatform.system}.default pkgs.fcitx5-gtk ];
  };
  fonts.packages = [ pkgs.noto-fonts-cjk-sans ];
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ];
  environment.systemPackages = with pkgs; [
    fastfetch btop fsel git firefox google-chrome
    wl-clipboard cliphist
    ripgrep fd fzf jq unzip zip _7zz
    mpv imv pwvucontrol brightnessctl libva-utils
    vscode python3 uv nodejs android-tools scrcpy appimage-run
  ];
}
