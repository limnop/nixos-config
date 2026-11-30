{ config, lib, pkgs, caelestia, ... }:
let
  hibernatePython = pkgs.python3.withPackages (python: [ python.pygobject3 ]);
  upstream = caelestia.packages.${pkgs.stdenv.hostPlatform.system};
  system = pkgs.stdenv.hostPlatform.system;
  m3shapes = caelestia.inputs.m3shapes.packages.${system}.default.override {
    inherit (pkgs) stdenv;
  };
  shell = (upstream.default.override {
    inherit m3shapes;
    hyprland = pkgs.hyprland.out;
    inherit (pkgs) stdenv;
    withCli = true;
  }).overrideAttrs (old: {
    postInstall = old.postInstall + ''
      config="$out/share/caelestia-shell"
      cp -r --no-preserve=mode ${./shell}/. "$config/"
      substituteInPlace "$config/modules/lock/Pam.qml" \
        --replace-fail 'config: "passwd"' 'config: "caelestia"'
      sed -i '0,/configDirectory: Quickshell.shellPath("assets\/pam.d")/s//configDirectory: "\/etc\/pam.d"/' "$config/modules/lock/Pam.qml"
      substituteInPlace "$config/modules/lock/Lock.qml" \
        --replace-fail '"python3"' '"${hibernatePython}/bin/python3"'
      substituteInPlace "$config/modules/bar/popouts/kblayout/KbLayoutModel.qml" \
        --replace-fail /usr/share/X11/xkb/rules/ ${pkgs.xkeyboard-config}/share/xkeyboard-config-2/rules/
    '';
  });
  theme = pkgs.runCommand "arona-sddm-login" {} ''
    mkdir -p "$out/share/sddm/themes/arona-sddm-login"
    cp -r ${./theme}/. "$out/share/sddm/themes/arona-sddm-login/"
  '';
in {
  services.greetd.enable = lib.mkForce false;
  services.displayManager = {
    defaultSession = "hyprland-uwsm";
    sddm = {
      enable = true;
      theme = "arona-sddm-login";
      extraPackages = [ pkgs.qt6.qt5compat pkgs.qt6.qtvirtualkeyboard ];
      settings.General.Numlock = "none";
      wayland = { enable = true; compositor = "kwin"; };
    };
  };
  programs.hyprland = { enable = true; withUWSM = true; };
  xdg.portal.configPackages = [ config.programs.hyprland.package ];
  services.gnome.gnome-keyring.enable = true;
  security.pam.services.caelestia = {};
  environment.systemPackages = with pkgs; [
    shell (caelestia.inputs.caelestia-cli.packages.${pkgs.stdenv.hostPlatform.system}.default)
    theme kdePackages.konsole ghostty
    hyprpolkitagent libnotify libxml2 gammastep trash-cli grim slurp
    fuzzel wtype kdePackages.dolphin glib bluez
  ];
  fonts.packages = with pkgs; [ material-symbols rubik nerd-fonts.caskaydia-cove ];
}
