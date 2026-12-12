{
  description = "macmo's home environments";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Prebuilt package index for comma, refreshed weekly upstream.
    nix-index-database = {
      url = "github:nix-community/nix-index-database";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Agent CLIs (claude-code, codex, opencode, antigravity-cli), updated daily upstream.
    # Deliberately not following our nixpkgs, so builds match
    # cache.numtide.com.
    llm-agents.url = "github:numtide/llm-agents.nix";
    # Custom oh-my-zsh plugin, not a flake.
    bark = {
      url = "github:macromogic/bark";
      flake = false;
    };
  };

  outputs = { nixpkgs, home-manager, nix-index-database, ... }@inputs:
    let
      # role is what a machine is for (local | remote); the platform module
      # follows from system, so hosts never pick it by hand. repo is where
      # the flake that autoupdate.nix switches lives, relative to $HOME:
      # this repository's checkout (layout "checkout") or a machine's own
      # flake built on it (layout "wrapper", see lib.mkLocalHome).
      # specialArgs reach every module beside `inputs` (this flake's inputs).
      mkHome = name: { system, username, role, repo, layout ? "checkout", modules ? [ ], specialArgs ? { } }:
        let
          isDarwin = nixpkgs.lib.hasSuffix "darwin" system;
        in
        home-manager.lib.homeManagerConfiguration {
          pkgs = nixpkgs.legacyPackages.${system};
          extraSpecialArgs = specialArgs // { inherit inputs; };
          modules = [
            nix-index-database.homeModules.nix-index
            ./home/common.nix
            ./home/agents.nix
            ./home/autoupdate.nix
            ./home/clones.nix
            ./home/switchboard.nix
            ./home/texlive.nix
            ./home/roles/${role}.nix
            (if isDarwin then ./home/platforms/darwin.nix else ./home/platforms/linux.nix)
            {
              nixConfig = { inherit name repo layout; };
              home.username = username;
              home.homeDirectory = (if isDarwin then "/Users/" else "/home/") + username;
            }
          ] ++ modules;
        };

      # One preset per kind of machine. Activate one directly with
      #   nix run home-manager -- switch --flake .#<name>
      # or build a machine's own flake on it with lib.mkLocalHome.
      presets = {
        "macmo@local" = {
          system = "aarch64-darwin";
          username = "macmo";
          role = "local";
          repo = "dev/nix-config";
          # Existing checkout, kept where it already was.
          modules = [
            ./home/hosts/mac.nix
            { nixConfig.clones.ytcc.path = "dev/ytcc"; }
            { nixConfig.clones.myanim.path = "dev/myanim"; }
          ];
        };

        "wh25@tdx" = {
          system = "x86_64-linux";
          username = "wh25";
          role = "remote";
          repo = "nix-config";
          modules = [
            ./home/shared-server.nix
            { nixConfig.texliveFull = true; }
          ];
        };

        # Dev servers: one config per username, shared by every server
        # that user has an account on.
        "wh25@remote" = {
          system = "x86_64-linux";
          username = "wh25";
          role = "remote";
          repo = "nix-config";
          modules = [
            ./home/shared-server.nix
            { nixConfig.texliveFull = true; }
          ];
        };

        "macmo@remote" = {
          system = "x86_64-linux";
          username = "macmo";
          role = "remote";
          repo = "nix-config";
          modules = [ ./home/shared-server.nix ];
        };

        # Windows desktop, WSL2 Ubuntu; mine alone, so not a shared server.
        "macmo@pc" = {
          system = "x86_64-linux";
          username = "macmo";
          role = "remote";
          repo = "nix-config";
          modules = [ ./home/hosts/pc.nix ];
        };
      };

      # A machine's own flake, kept out of this public repository, adds its
      # modules to a preset. Its autoupdate bumps the nix-config input
      # instead of pulling a checkout. In ~/.config/nix-local/flake.nix:
      #   inputs.nix-config.url = "github:macromogic/nix-config";
      #   outputs = { nix-config, ... }: {
      #     homeConfigurations.local = nix-config.lib.mkLocalHome {
      #       preset = "wh25@remote";
      #       modules = [ ./local.nix ];
      #     };
      #   };
      # name must match that homeConfigurations attribute, and repo the
      # flake's directory relative to $HOME.
      mkLocalHome = { preset, name ? "local", repo ? ".config/nix-local", modules ? [ ], specialArgs ? { } }:
        let
          p = presets.${preset} or (throw "nix-config: unknown preset ${preset}; one of: ${nixpkgs.lib.concatStringsSep ", " (builtins.attrNames presets)}");
        in
        mkHome name (p // {
          inherit repo specialArgs;
          layout = "wrapper";
          modules = (p.modules or [ ]) ++ modules;
        });
    in
    {
      lib = { inherit mkHome mkLocalHome presets; };

      homeConfigurations = builtins.mapAttrs mkHome presets;
    };
}
