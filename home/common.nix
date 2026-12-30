# Shared by every machine. Mirrors the old gist's _setup.sh.
{ config, pkgs, lib, inputs, ... }:

let
  # ZSH_CUSTOM for oh-my-zsh, holding plugins that are not in nixpkgs.
  omzCustom = pkgs.linkFarm "omz-custom" [
    { name = "plugins/bark"; path = inputs.bark; }
  ];

  agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  # The llm-agents wrapper defaults CLAUDE_CODE_CERT_STORE to `system`, whose
  # store comes up empty on macOS (UNABLE_TO_GET_ISSUER_CERT_LOCALLY). Restore
  # Claude Code's own default in the binary itself, so it holds however claude
  # is started (T3 Code, herdr, launchd), not only from a fresh shell.
  claude-code = pkgs.symlinkJoin {
    name = "claude-code-${agents.claude-code.version}";
    paths = [ agents.claude-code ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/claude --set-default CLAUDE_CODE_CERT_STORE bundled,system
    '';
  };
  # Antigravity CLI (`agy`). Its background updater cannot write to the
  # store; turn it off in the binary itself so it holds however agy is
  # started (T3 Code, herdr), not only from a fresh shell.
  antigravity-cli = pkgs.symlinkJoin {
    name = "antigravity-cli-${agents.antigravity-cli.version}";
    paths = [ agents.antigravity-cli ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/agy --set-default AGY_CLI_DISABLE_AUTO_UPDATE 1
    '';
  };
  # OpenCode 2.x, which T3 Code wants (>= 2.0.18). llm-agents installs it as
  # `opencode2` to coexist with its 1.x package; we only carry 2.x, so give
  # it upstream's name back. 2.x converts the 1.x database in place.
  opencode = pkgs.runCommand "opencode-${agents.opencode2.version}" { } ''
    mkdir -p $out/bin
    ln -s ${agents.opencode2}/bin/opencode2 $out/bin/opencode
  '';
  # T3 Code with paired sessions lasting two years instead of 30 days. Sessions
  # never renew, so each client would otherwise be re-paired with every
  # server monthly; the servers are reachable on the tailnet only, and a lost
  # device is revoked with `t3 auth session revoke`. The constant sits in a
  # bundle whose name changes per release, so the build fails if it moves
  # rather than quietly going back to 30 days. dist is copied, not linked:
  # node resolves symlinked modules to their target and would load the
  # original bundle. Wrapped as llm-agents wraps it, with its own node.
  # This package already honors T3CODE_DEV_MANAGED_POLICY_PATH in all builds.
  # Default it in the wrapper so CLI and user services use a per-user policy,
  # even without a login shell. A missing file means no managed policy;
  # callers can still override the path. Check the bundle at build time so
  # an upstream change cannot silently restore the machine-wide policy.
  t3code =
    let
      unwrapped = agents.t3code.unwrapped;
      node = inputs.llm-agents.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.nodejs_24;
    in
    pkgs.runCommand "t3code-${unwrapped.version}" { nativeBuildInputs = [ pkgs.makeBinaryWrapper pkgs.python3 ]; } ''
      src=${unwrapped}/libexec/t3code/apps/server
      dst=$out/libexec/t3code/apps/server
      mkdir -p $dst
      for f in $src/*; do
        [ "$(basename "$f")" = dist ] || ln -s "$f" $dst/
      done
      cp -r $src/dist $dst/dist
      chmod -R u+w $dst/dist
      python3 - "$dst/dist" <<'PY'
      import glob, re, sys

      dist = sys.argv[1]
      files = sorted(glob.glob(f"{dist}/*.mjs"))

      # Upstream 0.1.17+ minifies dist/*.mjs with Rolldown, so match structurally
      # around unminified string literals rather than identifier names.
      ttl_re = re.compile(
          r"""(class\s+extends\s+[\w$]+\(\)\([`"']t3/auth/SessionStore[`"']\)\s*\{\}[^;]*;"""
          r"""(?:\s*const\s+[\w$]+\s*=\s*[^;]+;)?"""
          r"""\s*const\s+[\w$]+\s*=\s*[\w$]+\()30(\)\s*[,;]\s*(?:const\s+)?[\w$]+\s*=\s*[\w$]+\(5\))"""
      )
      policy_re = re.compile(
          r"""\b(?:const|let)\s+[\w$]+\s*=\s*yield\*\s*[\w$]+\([\w$]+\([`"']T3CODE_DEV_MANAGED_POLICY_PATH[`"']\)\)\.pipe\([\w$]+\(\(\)\s*=>\s*[\w$]+\(\)\)\)"""
      )

      ttl_matches = 0
      policy_matches = 0
      for path in files:
          text = open(path, encoding="utf-8").read()
          new_text, n = ttl_re.subn(r"\g<1>730\g<2>", text)
          if n:
              ttl_matches += n
              open(path, "w", encoding="utf-8").write(new_text)
          policy_matches += len(policy_re.findall(text))

      if ttl_matches != 1:
          sys.exit(f"t3code: session TTL constant not found exactly once (found {ttl_matches})")
      if policy_matches != 1:
          sys.exit(f"t3code: unconditional managed policy override not found exactly once (found {policy_matches}); review upstream")
      PY
      makeWrapper ${lib.getExe node} $out/bin/t3 \
        --add-flags $dst/dist/bin.mjs \
        --set-default T3CODE_DEV_MANAGED_POLICY_PATH ${lib.escapeShellArg "${config.xdg.configHome}/t3/managed-policy.json"} \
        --prefix PATH : ${lib.makeBinPath agents.t3code.providerPackages}
      ln -s ${unwrapped}/share $out/share
    '';
  # Managed policy read by every `t3` server (path set in the wrapper above).
  # T3 enables only Codex and Claude by default; turn Antigravity on
  # everywhere, since every machine has `agy`. A policy may only add a
  # provider instance by locking it, so it can't be edited from the UI; to
  # change it, change it here. Each machine still needs its own `agy` login.
  # A bad policy keeps the server from starting, so check it at build time.
  t3ManagedPolicy = pkgs.runCommand "t3-managed-policy.json" {
    nativeBuildInputs = [ t3code ];
    policy = builtins.toJSON {
      schemaVersion = 1;
      organization = "nix-config";
      settings."providerInstances.antigravity" = {
        locked = true;
        value = {
          driver = "antigravity";
          displayName = "Antigravity";
          enabled = true;
          config.binaryPath = "agy";
        };
      };
    };
    passAsFile = [ "policy" ];
  } ''
    export HOME=$TMPDIR
    t3 policy check "$policyPath"
    cp "$policyPath" $out
  '';
in
{
  home.stateVersion = "25.11";
  programs.home-manager.enable = true;

  home.packages = with pkgs; [
    # LazyVim and its dependencies
    neovim
    ripgrep
    fd
    lazygit
    gnumake
    clang-tools
    unzip
    nodejs_24

    gh
    cmake
    sourceHighlight # used by LESSOPEN
    tmux
    screen
    uv
    herdr

    (writeShellApplication {
      name = "git-setup";
      runtimeInputs = [ git ];
      text = builtins.readFile ./../scripts/git-setup.sh;
    })
    claude-code
    opencode
    antigravity-cli # `agy`
    t3code # `t3`: T3 Code server and CLI
    (writeShellApplication {
      name = "t3-pair";
      runtimeInputs = [ t3code jq ];
      text = builtins.readFile ./../scripts/t3-pair.sh;
    })
    (writeShellApplication {
      name = "nix-config-init-local";
      runtimeInputs = [ coreutils gnused ];
      # A preset machine starts from its own preset; one that already has
      # its own flake must name one.
      text = ''
        TEMPLATE=${./../templates/local}
        CURRENT_PRESET=${lib.escapeShellArg (lib.optionalString (config.nixConfig.layout == "checkout") config.nixConfig.name)}
      '' + builtins.readFile ./../scripts/init-local.sh;
    })
    (writeShellApplication {
      name = "t3-update";
      runtimeInputs = [ openssh ];
      text = builtins.readFile ./../scripts/t3-update.sh;
    })
  ] ++ (with agents; [
    codex
  ]);

  # `, <cmd>` runs a command from nixpkgs without installing it. Also gives
  # zsh a command-not-found hint naming the package that provides <cmd>.
  programs.nix-index-database.comma.enable = true;

  # A project's toolchain (compilers, SDKs at the versions it needs) lives in
  # its own flake.nix; `use flake` in its .envrc loads it on cd. nix-direnv
  # caches the shell and keeps it from being garbage-collected.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    # Only "direnv: loading ...", not every exported variable.
    config.global.hide_env_diff = true;
  };

  # Resolve `nixpkgs#...` (comma, nix shell, nix run) to the pinned input
  # instead of re-downloading the latest unstable tarball.
  nix.registry.nixpkgs.flake = inputs.nixpkgs;

  home.sessionVariables = {
    LANG = "en_US.UTF-8";
    LC_ALL = "en_US.UTF-8";
    LESSOPEN = "| ${pkgs.sourceHighlight}/bin/src-hilite-lesspipe.sh %s";
    LESS = " -R ";
    # Versions come from the llm-agents input; a self-update cannot write
    # to the store. (claude-code's wrapper already disables its updater.)
    OPENCODE_DISABLE_AUTOUPDATE = "1";
    # T3 Code product events and T3 Connect relay tracing. Read by the server
    # and the desktop app (which picks it up from the login shell).
    T3CODE_TELEMETRY_ENABLED = "false";
  };

  xdg.configFile."t3/managed-policy.json".source = t3ManagedPolicy;

  home.file = {
    ".tmux.conf".source = ./../dotfiles/tmux.conf;
    ".screenrc".source = ./../dotfiles/screenrc;
  } // lib.genAttrs (import ./../agents/targets.nix) (_: {
    text = builtins.readFile ./../agents/AGENTS.md;
  });

  programs.zsh = {
    enable = true;
    # rustup/cargo, installed outside Nix.
    envExtra = ''
      [[ -f "$HOME/.cargo/env" ]] && . "$HOME/.cargo/env"
    '';
    autosuggestion.enable = true;
    syntaxHighlighting.enable = true;

    oh-my-zsh = {
      enable = true;
      plugins = [ "git" "z" "sudo" "tmux" "bark" ];
      custom = "${omzCustom}";
    };

    plugins = [{
      name = "powerlevel10k";
      src = pkgs.zsh-powerlevel10k;
      file = "share/zsh-powerlevel10k/powerlevel10k.zsh-theme";
    }];

    initContent = lib.mkMerge [
      # p10k instant prompt must run before anything that prints.
      (lib.mkBefore ''
        if [[ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh" ]]; then
          source "''${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-''${(%):-%n}.zsh"
        fi
      '')
      ''
        [[ -f ~/.p10k.zsh ]] && source ~/.p10k.zsh
        # Unmanaged on purpose: never commit secrets to this repo.
        [[ -f ~/.zshrc_secrets ]] && source ~/.zshrc_secrets
        export PATH="$HOME/.local/bin:$PATH"
        export PATH="$HOME/nora/bin:$PATH"
      ''
      # Per-machine settings kept out of this repo (CUDA, research
      # toolchains, conda, ...). Sourced last so they win on PATH.
      (lib.mkOrder 2000 ''
        # `if`, not `&&`: a missing file must not leave $? = 1 at the
        # first prompt.
        if [[ -f ~/.zshrc_host ]]; then source ~/.zshrc_host; fi
      '')
    ];
  };

  # Leftover installer copies in ~/.local/bin win over the Nix ones on PATH
  # (that dir must stay first for host toolchains), so point them out.
  home.activation.agentCliLeftovers = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    for f in "$HOME"/.local/bin/{claude,codex,opencode,agy} "$HOME"/.opencode/bin/opencode \
             "$HOME"/.nvm/versions/node/*/bin/{claude,codex,opencode}; do
      if [ -e "$f" ]; then
        echo "agent CLIs: leftover installer copy may shadow the Nix one: $f"
      fi
    done
  '';
}
