{ lib, pkgs, ... }:
let
  localStorePath = path: builtins.appendContext path { ${path}.path = true; };
  # These two proprietary clients were already packaged in this machine's Nix store.
  cachedApp = name: storePath: pkgs.symlinkJoin {
    name = "${name}-desktop";
    paths = [ (localStorePath storePath) ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      rm "$out/bin/${name}"
      makeWrapper "${localStorePath storePath}/bin/${name}" "$out/bin/${name}" \
        --add-flags --no-sandbox
    '';
  };
  cached = name: path: pkgs.symlinkJoin { inherit name; paths = [ (localStorePath path) ]; };
  rikkaBase = cached "rikka-base" "/nix/store/y3i8cz3a090kiqz1x25nn94dj82dafxb-rikka-base-0.1.8";
  rikkaFiles = cached "rikka-files" "/nix/store/mr4iq39h59n83bqqz1mxczm7jmbdb12w-rikka-files-0.1.8";
  rikkaComponents = [
    rikkaBase
    rikkaFiles
    (cached "rikka-settings" "/nix/store/24l69pgdj037wn4qc9sfqw13mxn28qzh-rikka-settings-0.1.8")
    (cached "rikka-terminal" "/nix/store/sja8mqksxz6iq23gn7g0pcg9sd507cr3-rikka-terminal-0.1.8")
    (cached "rikka-updates" "/nix/store/bnqhiffafvp40jvnyjklqdy2qmxfgmxp-rikka-updates-0.1.8")
  ];
  wallpaper = ./wallpaper.png;
  updateDesktop = pkgs.writeShellScript "limnon-desktop-settings" ''
    set -euo pipefail
    umask 077
    install -d "$HOME/.config/rikka" "$HOME/.config/fcitx5" "$HOME/Pictures/Wallpaper"

    # This local unit references an old user profile and can compete with Rikka's Fcitx launcher.
    legacy_unit="$HOME/.config/systemd/user/fcitx5.service"
    legacy_enable="$HOME/.config/systemd/user/default.target.wants/fcitx5.service"
    if [[ -f "$legacy_unit" && ! -L "$legacy_unit" ]] &&
      grep -Fxq 'ExecStart=%h/.nix-profile/bin/fcitx5' "$legacy_unit"; then
      if [[ -L "$legacy_enable" && "$(readlink -f -- "$legacy_enable")" == "$legacy_unit" ]]; then
        mv --backup=numbered -T -- "$legacy_enable" "$legacy_enable.before-reinstall"
      fi
      mv --backup=numbered -T -- "$legacy_unit" "$legacy_unit.before-reinstall"
    fi

    set_config() {
      local source="$1" target="$2"
      if [[ ! -e "$target" && ! -L "$target" ]]; then
        install -m 0600 "$source" "$target"
      fi
    }

    picture="$HOME/Pictures/Wallpaper/Breeze-Next-Dark.png"
    if [[ ! -e "$picture" && ! -L "$picture" ]]; then
      install -m 0644 ${wallpaper} "$picture"
    fi
    set_config /etc/limnon/desktop/fcitx5-profile "$HOME/.config/fcitx5/profile"
    set_config /etc/limnon/desktop/rikka-ime.toml "$HOME/.config/rikka/rikka.ime.toml"
    set_config /etc/limnon/desktop/rikka-appearance.toml "$HOME/.config/rikka/rikka.appearance.toml"
    set_config /etc/limnon/desktop/rikka-desk.toml "$HOME/.config/rikka/desk.toml"
  '';
in {
  environment.systemPackages = rikkaComponents ++ [
    (lib.hiPrio (cached "rikka-pam-helper" "/nix/store/c26676iq8p6nx3bzvsmcaf713hlp8k4v-rikka-pam-helper-0.1.8"))
    (cachedApp "workbuddy" "/nix/store/la9dv4ydp82p6k1xdi6dqvwdkrcjpxwz-workbuddy")
    (cachedApp "chatgpt" "/nix/store/3sh224n8r39xzrgy9rays3nf2n0jwpf9-chatgpt")
    pkgs.adwaita-icon-theme
    pkgs.hwdata
    pkgs.xdg-utils
    pkgs.xdg-user-dirs
    pkgs.xkeyboard-config
  ];
  environment.pathsToLink = [ "/share/hwdata" "/share/keymaps" "/share/thumbnailers" "/share/xdg-terminal-exec" ];
  environment.etc."rikka/catalog.json".text = builtins.toJSON {
    components = lib.mapAttrs (_: component: component // {
      version = "0.1.8";
      offer = "required";
      installed = true;
    }) {
      base = { name = "Rikka"; summary = "Desktop and session components"; };
      files = { name = "Files"; summary = "File manager and file chooser"; };
      settings = { name = "Settings"; summary = "Desktop and system settings"; };
      terminal = { name = "Terminal"; summary = "Terminal emulator"; };
      updates = { name = "Updates"; summary = "System updates and generations"; };
    };
  };
  # Normally written by rikka.nixosModules.default from rikka.configuration.*.
  # Without it the Settings app reports that Rikka does not manage this system
  # and refuses to edit anything (which also greys out the account-service fix).
  environment.etc."rikka/configuration.json".text = builtins.toJSON {
    flake = "/etc/nixos";
    modules = "/etc/nixos/rikka";
  };
  systemd.packages = rikkaComponents ++ [ pkgs.xdg-user-dirs ];
  services.dbus.packages = rikkaComponents;
  xdg.portal = {
    enable = true;
    extraPortals = [ rikkaBase rikkaFiles pkgs.xdg-desktop-portal-gtk ];
    configPackages = [ rikkaBase ];
  };
  hardware.graphics.enable = true;
  hardware.bluetooth.enable = true;
  programs.xwayland.enable = true;
  programs.dconf.enable = true;
  services.udisks2.enable = true;
  # Settings -> 用户 reads and writes the account picture through accountsservice,
  # which rikka.nixosModules.default enables; this hand-assembled system needs it
  # spelled out.
  services.accounts-daemon.enable = true;
  services.upower.enable = lib.mkDefault true;
  services.power-profiles-daemon.enable = lib.mkDefault true;
  services.geoclue2 = {
    enable = lib.mkDefault true;
    appConfig.rikka-shell = { isAllowed = true; isSystem = true; };
  };
  networking.networkmanager.plugins = [ pkgs.networkmanager-openvpn ];
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };
  security = {
    rtkit.enable = true;
    polkit.enable = true;
    pam.services.rikka-lock = {};
    wrappers.rikka-compositor = {
      source = "${rikkaBase}/bin/rikka-compositor";
      owner = "root";
      group = "root";
      capabilities = "cap_sys_nice+ep";
    };
  };

  services.greetd = {
    enable = true;
    settings.default_session = {
      user = "greeter";
      command = "${lib.getExe pkgs.tuigreet} --remember --cmd /run/wrappers/bin/rikka-compositor";
    };
  };
  i18n.inputMethod.fcitx5.waylandFrontend = true;
  systemd.user.units."app-org.fcitx.Fcitx5@autostart.service".enable = false;

  systemd.user.services = lib.listToAttrs (map (mimeClass: {
    name = "cliphist-${mimeClass}";
    value = {
      description = "Record ${mimeClass} clipboard history";
      wantedBy = [ "rikka-session.target" ];
      partOf = [ "rikka-session.target" ];
      unitConfig.ConditionEnvironment = "WAYLAND_DISPLAY";
      serviceConfig = {
        ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --type ${mimeClass} --watch ${pkgs.cliphist}/bin/cliphist store";
        Restart = "on-failure";
        RestartSec = "3s";
      };
    };
  }) [ "text" "image" ]) // {
    xdg-user-dirs.wantedBy = [ "graphical-session-pre.target" ];
  };

  systemd.services.limnon-desktop-settings = {
    description = "Apply Limnon's Rikka and WowType settings";
    before = [ "greetd.service" ];
    wantedBy = [ "greetd.service" ];
    path = [ pkgs.coreutils pkgs.diffutils pkgs.gnugrep ];
    unitConfig.RequiresMountsFor = "/home/limnon";
    serviceConfig = {
      Type = "oneshot";
      User = "limnon";
      Group = "limnon";
      Environment = "HOME=/home/limnon";
      ExecStart = updateDesktop;
    };
  };
  environment.etc."limnon/desktop/fcitx5-profile".text = ''
    [Groups/0]
    Name=Default
    Default Layout=us
    DefaultIM=wowtype

    [Groups/0/Items/0]
    Name=keyboard-us
    Layout=

    [Groups/0/Items/1]
    Name=wowtype
    Layout=

    [GroupOrder]
    0=Default
  '';
  environment.etc."limnon/desktop/rikka-ime.toml".text = ''
    [[sources]]
    engine = "wowtype"
    layout = "us"

    [[sources]]
    layout = "us"
  '';
  environment.etc."limnon/desktop/rikka-appearance.toml".text = ''
    material-source = "#6a5693"
    wallpaper = "Breeze-Next-Dark.png"
  '';
  environment.etc."limnon/desktop/rikka-desk.toml".text = ''
    [[desk]]
    wallpaper = "Breeze-Next-Dark.png"
    widget = []
  '';
}
