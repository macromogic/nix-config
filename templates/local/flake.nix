# This machine's own home-manager flake: a nix-config preset plus
# local.nix. Created by nix-config-init-local; kept out of the public
# nix-config repository. The daily autoupdate bumps the nix-config input
# and switches.
#   Check: nix build --no-link .#homeConfigurations.local.activationPackage
#   Apply: home-manager switch --flake .#local
# Try a local nix-config checkout without pushing it:
#   --override-input nix-config path:$HOME/<checkout>
{
  inputs.nix-config.url = "github:macromogic/nix-config";

  outputs = { nix-config, ... }: {
    homeConfigurations.local = nix-config.lib.mkLocalHome {
      # One of: nix eval --json .#lib.presets --apply builtins.attrNames
      #         (run in a nix-config checkout)
      preset = "@preset@";
      # This directory, relative to $HOME; autoupdate switches from here.
      repo = "@repo@";
      modules = [ ./local.nix ];
    };
  };
}
