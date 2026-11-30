{
  description = "Limnon NixOS installation";
  inputs = {
    nixpkgs.url = "tarball+https://mirrors.ustc.edu.cn/nix-channels/nixos-26.05/nixexprs.tar.xz";
    caelestia = {
      url = "github:caelestia-dots/shell/d999d4878ee4cec134168e60d913714566a8cfa6";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.quickshell.url = "git+https://git.outfoxxed.me/quickshell/quickshell?rev=9b0f339b19057f4731bf3b48293307d7ef241671";
      inputs.quickshell.inputs.nixpkgs.follows = "nixpkgs";
      inputs.caelestia-cli.url = "github:caelestia-dots/cli/82265df3665b40184e8bdc2165541e072c5a4971";
      inputs.caelestia-cli.inputs.nixpkgs.follows = "nixpkgs";
      inputs.caelestia-cli.inputs.caelestia-shell.follows = "";
    };
    wowtype = {
      url = "tarball+https://codeload.github.com/Gloridust/WowType/tar.gz/af506728714377b6c416045dc5baf06fadeb8014";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, wowtype, caelestia, ... }: {
    nixosConfigurations.nixos = nixpkgs.lib.nixosSystem {
      system = "x86_64-linux";
      specialArgs = { inherit wowtype caelestia; };
      modules = [ ./configuration.nix ./caelestia ];
    };
  };
}
