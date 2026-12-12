# My Mac (the local role on darwin).
{ lib, ... }:

{
  nixConfig.agents = {
    notes = lib.mkBefore (builtins.readFile ./../../agents/mac.md);
    skills.ticktick-add-task = ./../../agents/skills/ticktick-add-task;
  };
}
