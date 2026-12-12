# My Windows desktop, a WSL2 Ubuntu reached over the tailnet. Tailscale
# runs system-wide there, so the userspace one from shared-server.nix
# stays off.
{ lib, ... }:

{
  nixConfig.agents.notes = lib.mkBefore (builtins.readFile ./../../agents/pc.md);
}
