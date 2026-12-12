# Global agent instructions

These apply on every machine. A project's own AGENTS.md or CLAUDE.md adds to them.

## This environment is managed by Nix
Every tool in this user environment comes from Nix, declared in the
nix-config repo (github.com/macromogic/nix-config) and applied with
home-manager. Work the Nix way by default:

- Tools live in ~/.nix-profile/bin and /nix/store, not in apt or Homebrew
  locations. Find them with `command -v <cmd>`; never hard-code a path such
  as /usr/bin/<cmd> or /opt/homebrew/bin/<cmd>.
- Need a tool once: `, <cmd> args...` (comma) or
  `nix shell nixpkgs#<pkg> -c <cmd> args...`. Find which package provides a
  command with `, -p <cmd>`, or any file with `nix-locate <path>`.
- Need several tools for a while: `nix shell nixpkgs#<a> nixpkgs#<b>` for that
  shell only.
- Project with a flake.nix or shell.nix: enter it with `nix develop` or
  `nix-shell` and use its tools instead of installing anything. Your shell
  never runs direnv's hook, so in a project with an .envrc run commands as
  `direnv exec . <cmd>`. If direnv says the .envrc is blocked, run
  `direnv allow` only for one you wrote or read in this session; otherwise
  ask me.
- `nixpkgs#...` resolves to the same pinned nixpkgs as the rest of the
  environment, so these commands are quick and consistent across machines.
- Managed files such as ~/.zshrc, ~/.tmux.conf and this file are read-only
  links into /nix/store. Don't edit them; change their source instead (see
  below).
- Secrets live in ~/.zshrc_secrets. Never print, copy or commit its
  contents.

### Where a change goes
Not every machine needs everything. Put a change at the narrowest level
that fits:
- **Every machine** (agent CLIs, editor, shell, shared skills and these
  instructions): the nix-config repository. It is public: no hostnames,
  secrets or machine details there.
- **This machine only** (a toolchain, an option such as
  `nixConfig.texliveFull`, notes or skills for agents here): this machine's
  own flake, `~/.config/nix-local/local.nix`, an ordinary home-manager
  module. If that directory doesn't exist, the machine runs a plain preset;
  `nix-config-init-local` creates it, but ask me first. Its header says how
  to check a change; the daily update (07:00) applies it, so treat an edit
  there like installing software (see below).
- **One project** (a compiler or SDK at the version it needs): that
  project's flake.nix devShell, with `use flake` in its .envrc.
- **Shell settings only** on this machine (PATH, conda, CUDA variables):
  ~/.zshrc_host.

## Git
Whether you may manage git is decided per project. By default you may not.

- Without approval, never commit or push, and don't rewrite or move history:
  no `git commit`, `push`, `commit --amend`, `rebase`, `merge`, `reset`,
  `tag`, branch deletion or force-push. Reading git state (`status`, `diff`,
  `log`, `blame`, `show`) and editing files in the working tree are fine.
- Approval comes from either:
  - the project's own AGENTS.md or CLAUDE.md, for example a line saying
    "Agents may commit" or "Agents may commit and push"; or
  - my explicit instruction in the current session, which lasts for that
    session only and covers only what I named (commit is not push).
- When the work is ready and you have no approval, stop and say so. You can
  suggest a commit message, but leave committing to me.
- Even with approval: follow the repository's commit style, never commit
  secrets, and never force-push or push to a branch I didn't name.
- Before committing, `git fetch` and stop if the branch is behind its
  upstream (some repos get daily bot commits). Write the message to a file
  with a blank line between subject and body, and check the subject with
  `git log -1 --format=%s`. Never chain commit and push in one command;
  check each result before the next step.

## Installing software
- Never install software on your own: no apt, brew, `pip install --user`,
  `npm install -g`, `cargo install`, `nix profile install`,
  `nix-env -i` or similar. If a tool is needed permanently, say so and
  suggest where it goes (see "Where a change goes"). Edit nix-config or
  local.nix for it only when I agree, check it with `nix build`, and
  leave `home-manager switch` to me.
- comma's package picker needs a terminal. If `, <cmd>` reports several
  providers or fails with "Failed to open tty", pick the package from
  `, -p <cmd>` and use `nix shell nixpkgs#<pkg> -c <cmd>` instead.
- Project-local dependencies (a virtualenv, `npm install` inside the project)
  are fine when the task needs them.
