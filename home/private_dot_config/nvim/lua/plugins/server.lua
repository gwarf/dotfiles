-- Server profile, deployed only on hosts outside desktops (hosts.yaml):
-- minimal editing, so nothing is downloaded or compiled after plugin install.
return {
  { "mason-org/mason.nvim", enabled = false },
  { "mason-org/mason-lspconfig.nvim", enabled = false },
  {
    "neovim/nvim-lspconfig",
    -- LazyVim core enables lua_ls; without its binary every Lua buffer logs
    -- an invalid-config error.
    opts = function(_, opts)
      opts.servers = {}
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    -- Parsers bundled with neovim only; installing more needs the
    -- tree-sitter CLI and a C compiler.
    opts = function(_, opts)
      opts.ensure_installed = {}
    end,
  },
  {
    "saghen/blink.cmp",
    opts = { fuzzy = { implementation = "lua" } },
  },
}
