# User-level CLIs: the standalone tools, and the modern-unix staples
# that are MORE than packages — each of those generates shell
# integration, aliases or config through its Home Manager module, which
# is also how the catppuccin module themes them (autoEnable). The plain
# no-config binaries of the same family live in
# modules/common/packages.nix with the other system CLIs.
#
# Interactive-shell ALIASES only (ls -> eza, cat -> bat) — aliases
# never expand inside scripts, so anything calling the real coreutils
# keeps them. ripgrep/fd binaries arrive via neovim.nix (editor
# dependencies); fzf's package and SHELL side live here (Ctrl+T file
# picker, Alt+C cd — no Ctrl+R widget, so atuin owns that key
# uncontested).
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:

{
  home.packages = with pkgs; [
    croc
    # TestVersionWithoutHostname shells out to sandbox-exec, which the
    # darwin build sandbox refuses ("sandbox_apply: Operation not
    # permitted") — so the test fails everywhere it builds, Hydra
    # included, and the darwin binary is never cached. Skipping that one
    # test on darwin keeps the rest of the suite.
    (
      if pkgs.stdenv.hostPlatform.isDarwin then
        flyctl.overrideAttrs (old: {
          checkFlags = (old.checkFlags or [ ]) ++ [ "-skip=^TestVersionWithoutHostname$" ];
        })
      else
        flyctl
    )
    # sends WoL magic packets; the target PC's BIOS/NIC must have
    # wake-on-LAN enabled or the packet is silently ignored
    wakeonlan
  ];

  # comma: `, <cmd>` runs any program from nixpkgs without installing it
  # (one-off tools, trying things out). Backed by nix-index-database's
  # prebuilt index — refreshed by `nix flake update`, never built locally.
  # Bonus: nix-index's command-not-found handler tells you which package
  # provides a missing command.
  imports = [ inputs.nix-index-database.homeModules.nix-index ];

  programs = {
    nix-index.enable = true;
    nix-index-database.comma.enable = true;

    # fuzzy-anything: Ctrl+T files, Alt+C directories, **<Tab> completion.
    # No history widget: atuin owns Ctrl-R (shell.nix). An empty
    # command is the module's documented way to leave the key unbound;
    # a declared fzf widget beside atuin's warns on every eval.
    fzf = {
      enable = true;
      historyWidget.command = "";
    };

    # cat with syntax highlighting + git gutters; degrades to plain
    # output when piped, which is what makes the alias safe
    bat.enable = true;

    # ls with colors, git status and tree mode; the module's default
    # aliases cover ls/ll/la/lt
    eza.enable = true;

    # terminal file manager (async, image previews in ghostty). The zsh
    # integration adds `y`: like yazi, but the shell cd's to wherever
    # navigation ended when it quits. Wrapper name pinned: the default
    # varies by home.stateVersion (`yy` before 26.05), and the fleet
    # spans both sides of that line
    yazi = {
      enable = true;
      shellWrapperName = "y";

      # j/k inverted. prepend_keymap rather than a bare `keymap`: prepend
      # wins over the defaults while leaving every other binding intact,
      # where a plain keymap would replace the whole default set.
      keymap.mgr.prepend_keymap = [
        {
          on = [ "j" ];
          run = "arrow -1";
          desc = "Move cursor up";
        }
        {
          on = [ "k" ];
          run = "arrow 1";
          desc = "Move cursor down";
        }
      ];
    };

    # system monitor: GPU stats, per-process I/O, mouse support
    btop.enable = true;
  };

  home.shellAliases.cat = "bat";

  # the catppuccin yazi port paints an opaque base colour over the
  # whole UI, hiding ghostty's translucent background; the module's
  # link is replaced by the same file with that one fill reset, so the
  # terminal shows through. The rewrite happens at build time: reading
  # the port at evaluation time would turn the mac's eval into a mac
  # build. The build fails if the port no longer carries the line.
  xdg.configFile."yazi/theme.toml".source =
    let
      cat = config.catppuccin;
      port = "${cat.sources.yazi}/${cat.yazi.flavor}/catppuccin-${cat.yazi.flavor}-${cat.yazi.accent}.toml";
    in
    lib.mkForce (
      pkgs.runCommand "yazi-theme-transparent" { } ''
        sed -E 's/^overall = \{ bg = "#[0-9a-fA-F]{6}" \}$/overall = { bg = "reset" }/' ${port} > $out
        grep -q '^overall = { bg = "reset" }$' $out
      ''
    );
}
