# Per-machine additions for the agent CLIs: notes appended to the shared
# instructions (agents/AGENTS.md, from common.nix) and extra skills. Hosts
# here and a machine's own flake (local.nix) set them the same way; hosts
# use lib.mkBefore, so a machine's own notes come after its preset's (the
# module system would otherwise put the later module first).
{ config, lib, ... }:

let
  cfg = config.nixConfig.agents;
in
{
  options.nixConfig.agents = {
    notes = lib.mkOption {
      type = lib.types.lines;
      default = "";
      example = ''
        ## This machine
        - Two A100s; CUDA comes from the system, not Nix.
      '';
      description = "Markdown appended to every agent's global instructions.";
    };
    skills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      example = lib.literalExpression "{ my-skill = ./skills/my-skill; }";
      description = "Skills to link into every agent, by name: directories holding a SKILL.md.";
    };
  };

  config.home.file =
    lib.genAttrs (import ./../agents/targets.nix) (_: {
      text = lib.mkIf (cfg.notes != "") (lib.mkAfter cfg.notes);
    })
    // lib.concatMapAttrs
      (name: dir: lib.genAttrs [ ".claude/skills/${name}" ".codex/skills/${name}" ] (_: { source = dir; }))
      cfg.skills;
}
