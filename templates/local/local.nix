# This machine's additions to its nix-config preset: an ordinary
# home-manager module. Hostnames and machine details are fine here; they
# never reach the public repository. Something every machine should get
# belongs in nix-config instead, and a single project's toolchain in that
# project's flake.nix (with direnv).
{ config, lib, pkgs, ... }:

{
  home.packages = with pkgs; [
    # gcc13
  ];

  # nix-config's own switches, for example:
  # nixConfig.texliveFull = true;

  # Appended to every agent's global instructions (CLAUDE.md, AGENTS.md, ...).
  # nixConfig.agents.notes = ''
  #   ## Local notes
  #   - ...
  # '';

  # Skills only this machine has: directories holding a SKILL.md.
  # nixConfig.agents.skills.my-skill = ./skills/my-skill;
}
