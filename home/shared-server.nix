# Servers shared with other users, where I have no root: Tailscale runs
# per user, and agents are told to keep off system-wide state.
{ lib, ... }:

{
  imports = [ ./tailscale-userspace.nix ];

  nixConfig.agents.notes = lib.mkBefore (builtins.readFile ./../agents/shared-server.md);
}
