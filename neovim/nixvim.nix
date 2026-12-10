{inputs, ...}: {
  imports = [
    ./options.nix
    ./keymaps.nix
    ./nvim-tree.nix
    ./conform.nix
    ./autocommands.nix
    ./nvim-notify.nix
    ./lsp.nix
    ./completion.nix
    #./codeium.nix
    ./copilot.nix
    ./copilot-lua.nix
    ./treesitter.nix
    ./neogit.nix
    ./telescope.nix
    ./fugitive.nix
    ./tmux-navigator.nix
    ./codesnap.nix
    ./vimtex.nix
    ./avante.nix
    ./opencode.nix
    ./dadbod.nix
  ];
  programs.nixvim = {
    enable = true;
    nixpkgs.config.allowUnfree = true;
    # Explicitly use the system nixpkgs (nixvim input follows it)
    nixpkgs.source = inputs.nixpkgs;

    globals.mapleader = " ";

    plugins.web-devicons.enable = true;
  };
}
