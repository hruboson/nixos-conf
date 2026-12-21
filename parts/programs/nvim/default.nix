{ self, inputs, ... }: {
  flake.nixosModules.nvim =
    {
      pkgs,
      lib,
      username,
      ...
    }:
    let
      home =
        {
          pkgs,
          lib,
          config,
          ...
        }:
        let
          sfx-player = pkgs.vimUtils.buildVimPlugin {
            pname = "nvim.sfx_player";
            version = "2026-09-27";
            src = pkgs.fetchFromGitHub {
              owner = "monok-robeto";
              repo = "nvim.sfx_player";
              rev = "360145045f759eaee6b28db77781f6b6b8fbd052";
              hash = "sha256-UGFbK9wzaZ1OrX3+gYKelzjr81F7okviank0pAum+FQ=";
            };
          };
        in
        {
          imports = [ inputs.nixvim.homeModules.nixvim ];

          programs.nixvim = {
            nixpkgs.source = inputs.nixpkgs; # fixes issue with conflicting luajit (most likely caused by gamescope)
            nixpkgs.config.allowUnfree = true;

            enable = true;
            defaultEditor = true;
            viAlias = true;
            vimAlias = true;

            colorschemes.vague.enable = true;

            extraPackages = with pkgs; [
              curl

              php
              phpactor
              php83Packages.php-cs-fixer
              stylua

              # formatters
              nixfmt # may be nixfmt-rfc-style on older nixpkgs
              prettier # may be nodePackages.prettier on older nixpkgs
              black
              isort
              go # provides gofmt
              clang-tools # provides clang-format

              # linters
              html-tidy

			  # for sfx_player
              mpv
              ffmpeg
            ];

            globals = {
              mapleader = " ";
              maplocalleader = "\\";
              loaded_netrw = 1;
              loaded_netrwPlugin = 1;
              nvim_tree_respect_buf_cwd = 1;
            };

            opts = {
              clipboard = "unnamedplus";
              number = true;
              nu = true;
              relativenumber = true;
              mouse = "a";
              incsearch = true;
              ignorecase = true;
              smartcase = true;
              hlsearch = true;
              wrap = false;
              shiftwidth = 4;
              tabstop = 4;
              termguicolors = true;
              undofile = true;
              inccommand = "nosplit";
              scrolloff = 10;
              mousemoveevent = true;
              fillchars = {
                eob = " ";
                fold = " ";
                foldopen = "󰅀";
                foldsep = " ";
                foldclose = "";
              };

              # ufo folds
              foldcolumn = "1";
              foldmethod = "expr";
              foldexpr = "v:lua.vim.treesitter.foldexpr()";
              foldlevel = 20;
              foldlevelstart = 20;
              foldenable = true;
            };

            plugins = {

              # CORE
              treesitter = {
                enable = true;
                settings = {
                  highlight = {
                    enable = true;
                    additional_vim_regex_highlighting = true;
                  };
                  indent.enable = false;
                };
                grammarPackages = with config.programs.nixvim.plugins.treesitter.package.builtGrammars; [
                  c
                  go
                  csv
                  php
                  css
                  nix
                  vim
                  zsh
                  lua
                  cpp
                  xml
                  html
                  yaml
                  vhdl
                  bash
                  yuck
                  java
                  json
                  glsl
                  scss
                  make
                  toml
                  diff
                  ninja
                  regex
                  kitty
                  gosum
                  latex
                  cmake
                  python
                  luadoc
                  phpdoc
                  vimdoc
                  desktop
                  c_sharp
                  arduino
                  doxygen
                  php_only
                  gdscript
                  markdown
                  gitignore
                  typescript
                  dockerfile
                  xresources
                  javascript
                ];
                package = pkgs.vimPlugins.nvim-treesitter;
              };
              treesitter-textobjects = {
                enable = true;
                settings.select.lookahead = true;
              };
              nvim-tree = {
                enable = true;
                settings = {
                  view = {
                    width = 30;
                    preserve_window_proportions = true;
                    cursorline = false;
                  };
                  renderer.group_empty = true;
                  filters = {
                    dotfiles = false;
                    custom = [
                      "^node_modules$"
                      "^\\.venv$"
                      "^__pycache__$"
                      "^build$"
                      # Unity
                      "^Library$"
                      "^Temp$"
                      "^Logs$"
                      "^obj$"
                      "\\.meta$"

                      # .NET / C#
                      "\\.csproj$"
                      "\\.csproj\\.user$"
                    ];
                  };
                  git.ignore = false;
                  auto_reload_on_write = true;
                  on_attach = {
                    __raw = /* lua */ ''
                      function(bufnr)
                        local api = require("nvim-tree.api")
                        api.config.mappings.default_on_attach(bufnr)

                        local opts = { buffer = bufnr, noremap = true, silent = true, nowait = true }

                        -- Rebind change-root from C to <leader>cc
                        vim.keymap.del("n", "C", { buffer = bufnr })
                        vim.keymap.set("n", "<leader>cc", api.tree.change_root_to_node, vim.tbl_extend("force", opts, {
                          desc = "Change NvimTree root",
                        }))

                        -- Multi-move extension
                        local marked_files = {}

                        local function toggle_mark()
                          local node = api.tree.get_node_under_cursor()
                          if not node or node.type ~= "file" then
                            return
                          end

                          if marked_files[node.absolute_path] then
                            marked_files[node.absolute_path] = nil
                            vim.notify("Unmarked: " .. node.name)
                          else
                            marked_files[node.absolute_path] = true
                            vim.notify("Marked: " .. node.name)
                          end
                        end

                        local function move_marked()
                          local node = api.tree.get_node_under_cursor()
                          if not node or node.type ~= "directory" then
                            vim.notify("Cursor must be on a folder!", vim.log.levels.ERROR)
                            return
                          end

                          local target_dir = node.absolute_path
                          for path, _ in pairs(marked_files) do
                            local filename = vim.fn.fnamemodify(path, ":t")
                            local new_path = target_dir .. "/" .. filename
                            vim.fn.rename(path, new_path)
                            vim.notify("Moved " .. filename .. " → " .. target_dir)
                          end

                          marked_files = {}
                          api.tree.reload()
                        end

                        vim.keymap.set("n", "mm", toggle_mark, vim.tbl_extend("force", opts, {
                          desc = "Mark/unmark file for move",
                        }))
                        vim.keymap.set("n", "mM", move_marked, vim.tbl_extend("force", opts, {
                          desc = "Move marked files here",
                        }))
                        -- play audio files in sfx_player
                        require("nvim.sfx_player").nvimtree_attach(bufnr)
                      end
                    '';
                  };
                };
              };
              web-devicons = {
                enable = true;
                autoLoad = true;
                settings = {
                  color_icons = true;
                };
              };
              conform-nvim = {
                enable = true;
                settings = {
                  formatters_by_ft = {
                    nix = [
                      "nixfmt"
                      "injected"
                    ];
                    lua = [ "stylua" ];
                    javascript = [ "prettier" ];
                    typescript = [ "prettier" ];
                    json = [ "prettier" ];
                    markdown = [ "prettier" ];
                    python = [
                      "black"
                      "isort"
                    ];
                    go = [ "gofmt" ];
                    cpp = [ "clang-format" ];
                    c = [ "clang-format" ];
                    cs.__raw = "{ lsp_format = 'prefer' }";
                    php = [ "php_cs_fixer" ];
                    html = [ "prettier" ];

                    # fallback
                    "_" = [ "prettier" ];
                  };
                  formatters = {
                    injected = {
                      options = {
                        lang_to_formatters = {
                          lua = [ "stylua" ];
                        };
                      };
                    };
                  };
                };
              };
              mini-completion.enable = true;
              nvim-ufo = {
                # better folds
                enable = true;
                #callSetup = true;

                settings = {
                  provider_selector = /* lua */ ''
                    function(_, filetype, _)
                    	if filetype == "markdown" then
                    		return { "treesitter" }
                    	end
                    	return { "treesitter", "indent" }
                    end
                  '';
                };
              };
              nvim-autopairs.enable = true;

              # HANDY
              telescope = {
                enable = true;
                extensions = {
                  undo.enable = true;
                };
                settings = {
                  defaults = {
                    file_ignore_patterns = [
                      "lib/.*"
                      "lib\\.*"
                      "node_modules/.*"
                      "node_modules\\.*"
                      ".git/.*"
                      ".git\\.*"
                      # unity
                      "Library/.*"
                      "Temp/.*"
                      "obj/.*"
                      "%.meta$"
                    ];
                  };
                };
              };
              git-conflict = {
                enable = true;
                settings = {
                  default_mappings = false;
                  default_commands = true;
                  disable_diagnostics = false; # plugin uses removed diagnostic API
                  list_opener = "copen";
                  highlights = {
                    incoming = "DiffAdd";
                    current = "DiffText";
                  };
                };
              };
              aerial = {
                enable = true;
                settings = {
                  backends = [
                    "treesitter"
                    "lsp"
                    "markdown"
                    "man"
                  ];
                  disable_max_lines = 9000;
                  highlight_on_hover = true;
                };
              };
              lazygit.enable = true;
              visual-multi.enable = true;

              # PRETTY
              statuscol = {
                enable = true;
                settings = {
                  relculright = false;
                  segments = [
                    {
                      # folds
                      text = [ { __raw = "require('statuscol.builtin').foldfunc"; } ];
                      click = "v:lua.ScFa";
                    }
                    /*
                      {
                        # diagnostics
                        sign = { __raw = "namespace = { 'diagnostic/signs' }, maxwidth = 2, auto = true"; };
                        click = "v:lua.ScSa";
                      }
                    */
                    {
                      # line numbers
                      text = [ { __raw = "require('statuscol.builtin').lnumfunc"; } ];
                      condition = [
                        true
                        { __raw = "require('statuscol.builtin').not_empty"; }
                      ];
                      click = "v:lua.ScLa";
                    }
                  ];
                };
              };
              dashboard.enable = true;
              scrollview.enable = true;
              illuminate.enable = true;
              treesitter-context = {
                enable = true;
                settings = {
                  max_lines = 5;
                  mode = "topline";
                  line_numbers = false;
                };
              };
              render-markdown.enable = true;
              image = {
                enable = true;
                settings = {
                  backend = "kitty";
                };
              };

              # MISC
              neocord.enable = true;
              zen-mode.enable = true;

              # IDE (AUTOCOMPLETE, LSP, AGENTS, ...)
              lsp = {
                enable = true;

                keymaps = {
                  lspBuf = {
                    gd = "definition";
                    gD = "declaration";
                    gi = "implementation";
                    gr = "references";
                    K = "hover";
                    "<leader>rn" = "rename";
                    "<leader>ca" = "code_action";
                  };
                  diagnostic = {
                    "[d" = "goto_prev";
                    "]d" = "goto_next";
                    "<leader>e" = "open_float";
                  };
                };

                # by specifying package you automatically install it system-wide
                servers = {
                  # Nix
                  nil_ls = {
                    enable = true;
                    filetypes = [
                      "nix"
                      "flake"
                    ];
                    autostart = true;
                    settings = {
                      nix = {
                        flake = {
                          autoArchive = false;
                        };
                      };
                    };
                  };

                  # JS/TS
                  ts_ls = {
                    enable = true;
                    filetypes = [
                      "javascript"
                      "typescript"
                      "javascriptreact"
                      "typescriptreact"
                    ];
                    rootMarkers = [
                      ".git"
                      ".gitignore"
                      ".gitattributes"
                    ];
                    autostart = true;
                  };

                  # Go
                  gopls = {
                    enable = true;
                    filetypes = [
                      "go"
                      "gomod"
                      "gowork"
                      "gotmpl"
                    ];
                    rootMarkers = [
                      ".git"
                      ".gitignore"
                      ".gitattributes"
                      "go.mod"
                    ];
                    autostart = true;
                    settings = {
                      gopls = {
                        analyses = {
                          unusedparams = true;
                          shadow = true;
                        };
                        staticcheck = true;
                      };
                    };
                  };

                  # Python
                  pyright = {
                    enable = true;
                    filetypes = [
                      "python"
                      "py"
                    ];
                    rootMarkers = [
                      ".git"
                      ".gitignore"
                      ".gitattributes"
                      "main.py"
                      "shell.nix"
                    ];
                    autostart = true;
                    package = pkgs.pyright;
                  };

                  # C/CPP
                  clangd = {
                    enable = true;
                    filetypes = [
                      "c"
                      "cpp"
                      "h"
                      "hpp"
                    ];
                    rootMarkers = [
                      ".git"
                      ".gitignore"
                      "CMakeLists.txt"
                      "compile_commands.json"
                    ];
                    autostart = true;
                    package = pkgs.clang-tools;
                    cmd = [
                      "clangd"
                      "--background-index"
                      "--clang-tidy"
                      "--header-insertion=iwyu"
                      "--completion-style=detailed"
                      "--function-arg-placeholders"
                      "--fallback-style=llvm"
                    ];
                  };

                  # PHP
                  phpactor = {
                    enable = true;
                    filetypes = [ "php" ];
                    autostart = true;
                    rootMarkers = [
                      ".git"
                      "composer.json"
                      "composer.lock"
                    ];
                    package = pkgs.phpactor;
                  };

                  # HTML
                  html = {
                    enable = true;
                    filetypes = [
                      "html"
                      "templ"
                    ];
                    settings = {
                      html = {
                        validate = {
                          scripts = true;
                          styles = true;
                        };
                      };
                      css.validate = true;
                      javascript.validate = true;
                    };
                  };
                };
              };

              lsp-lines.enable = true;
              #lsp-format.enable = true; !this is autoformatting on save, not for me
              #lspsaga.enable = true;

              lint = {
                enable = true;
                lintersByFt = {
                  html = [ "tidy" ];
                };

                linters.tidy = {
                  cmd = lib.getExe pkgs.html-tidy;
                  args = [
                    "-quiet"
                    "-errors"
                    "--gnu-emacs"
                    "yes"
                    "--custom-tags"
                    "inline"
                    "--drop-empty-elements"
                    "no"
                  ];
                };
              };

              fidget.enable = true;
              roslyn = {
                enable = true;
                settings = {
                  # optional; roslyn.nvim defaults are fine to start with
                  silent = true;
                };
              };
            };

            extraPlugins = with pkgs.vimPlugins; [
              nvim-cokeline
              plenary-nvim # cokeline dependency
              lazyjj-nvim
              sfx-player
            ];

            keymaps = [
              # INSERT
              {
                mode = "i";
                key = "<C-H>";
                action = "<C-W>";
                options.desc = "Ctrl+Backspace";
              }
              {
                mode = "i";
                key = "<C-BS>";
                action = "<C-W>";
                options.desc = "Ctrl+Backspace (neovide)";
              }
              {
                mode = "i";
                key = "<C-Del>";
                action = "<C-o>\"_dw";
                options.desc = "Ctrl+Delete";
              }

              # NORMAL - navigation
              {
                mode = "n";
                key = "<TAB>";
                action = ":bn<cr>";
                options.desc = "Next buffer";
              }
              {
                mode = "n";
                key = "<S-Tab>";
                action = ":bp<cr>";
                options.desc = "Prev buffer";
              }
              {
                mode = "n";
                key = "<C-x>";
                action = ":NvimTreeToggle<cr>";
                options.desc = "Toggle NvimTree";
              }
              {
                mode = "n";
                key = "<Esc>";
                action = "<cmd>noh<CR>";
                options.desc = "Clear highlight";
              }
              {
                mode = "n";
                key = "U";
                action = "<C-r>";
                options.desc = "Redo";
              }
              /*
                {
                  mode = "n";
                  key = "<leader>format";
                  action = "<cmd>lua require('conform').format()<CR>";
                  options.desc = "Format buffer";
                } -- I honestly never use this binding
              */
              {
                mode = "n";
                key = "=";
                action = "<cmd>lua require('conform').format({ range = { start = { vim.fn.line('.'), 0 }, ['end'] = { vim.fn.line('.'), -1 } } })<CR>";
                options.desc = "Format line";
              }

              # NORMAL - LSP
              {
                mode = "n";
                key = "gD";
                action = "<cmd>lua vim.lsp.buf.declaration()<CR>";
                options.desc = "Go to declaration";
              }
              {
                mode = "n";
                key = "gd";
                action = "<cmd>lua vim.lsp.buf.definition()<CR>";
                options.desc = "Go to definition";
              }
              {
                mode = "n";
                key = "<leader>sr";
                action = "<cmd>lua vim.lsp.buf.rename()<CR>";
                options.desc = "Rename";
              }
              {
                mode = "n";
                key = "<leader>ac";
                action = "<cmd>lua vim.lsp.buf.code_action()<CR>";
                options.desc = "Code action";
              }
              {
                mode = "n";
                key = "<leader>f";
                action = "<cmd>lua vim.lsp.buf.code_action()<CR>";
                options.desc = "Quick fix";
              }
              {
                mode = "n";
                key = "<leader>cm";
                action = "<cmd>:AerialToggle right<cr>";
                options.desc = "Toggle code outline window";
              }

              # NORMAL - misc
              {
                mode = "n";
                key = "<leader>rme";
                action = ":%s/\r//g<CR>";
                options.desc = "Remove ^M carriage returns";
              }
              {
                mode = "n";
                key = "<leader>k";
                action = "<cmd>:Keymaps<cr>";
                options.desc = "Show and search for keymaps";
              }

              # NORMAL - void deletes (don't yank on delete)
              {
                mode = "n";
                key = "d";
                action = "\"_d";
              }
              {
                mode = "n";
                key = "dd";
                action = "\"_dd";
              }
              {
                mode = "n";
                key = "D";
                action = "\"_D";
              }
              {
                mode = "n";
                key = "x";
                action = "\"_x";
              }
              {
                mode = "n";
                key = "X";
                action = "\"_X";
              }
              {
                mode = "n";
                key = "s";
                action = "\"_s";
              }
              {
                mode = "n";
                key = "S";
                action = "\"_S";
              }
              {
                mode = "n";
                key = "gx";
                action = "\"_gx";
              }

              # NORMAL - Telescope
              {
                mode = "n";
                key = "<leader>tf";
                action = "<cmd>Telescope find_files<CR>";
                options.desc = "Find files";
              }
              {
                mode = "n";
                key = "<leader>tg";
                action = "<cmd>Telescope live_grep<CR>";
                options.desc = "Live grep";
              }
              {
                mode = "n";
                key = "<leader>tb";
                action = "<cmd>Telescope buffers<CR>";
                options.desc = "Buffers";
              }
              {
                mode = "n";
                key = "<leader>to";
                action = "<cmd>Telescope oldfiles<CR>";
                options.desc = "Old files";
              }
              {
                mode = "n";
                key = "<leader>ts";
                action = "<cmd>Telescope grep_string<CR>";
                options.desc = "Grep string";
              }
              {
                mode = "n";
                key = "<leader>tu";
                action = "<cmd>Telescope undo<CR>";
                options.desc = "Undo history";
              }
              {
                mode = "n";
                key = "<leader>tc";
                action = "<cmd>Telescope conflicts<CR>";
                options.desc = "Git conflicts";
              }
              {
                mode = "n";
                key = "<leader>tp";
                action = "<cmd>Telescope neoclip plus<CR>";
                options.desc = "Clipboard";
              }

              {
                mode = "n";
                key = "<leader>lg";
                action = "<cmd>LazyGit<cr>";
                options.desc = "LazyGit";
              }
              {
                mode = "n";
                key = "<leader>lj";
                action = "<cmd>LazyJJ<cr>";
                options.desc = "LazyJJ";
              }

              # NORMAL - ufo
              {
                mode = "n";
                key = "fo";
                action = "zc";
                options.desc = "Close fold at cursor";
              }
              {
                mode = "n";
                key = "fu";
                action = "zo";
                options.desc = "Open fold at cursor";
              }
              {
                mode = "n";
                key = "ff";
                action = "za";
                options.desc = "Toggle fold at cursor";
              }
              {
                mode = "n";
                key = "fU";
                action = "<cmd>lua require('ufo').openAllFolds()<CR>";
                options.desc = "Open all folds (UFO)";
              }
              {
                mode = "n";
                key = "fF";
                action = "<cmd>lua require('ufo').closeAllFolds()<CR>";
                options.desc = "Close all folds (UFO)";
              }

              # NORMAL - git conflicts
              {
                mode = "n";
                key = "<leader>gl";
                action = "<cmd>GitConflictListQf<CR>";
                options.desc = "List git conflicts (quickfix)";
              }
              {
                mode = "n";
                key = "<leader>gc";
                action = "<cmd>GitConflictChooseOurs<CR>";
                options.desc = "Accept current (ours)";
              }
              {
                mode = "n";
                key = "<leader>gi";
                action = "<cmd>GitConflictChooseTheirs<CR>";
                options.desc = "Accept incoming (theirs)";
              }
              {
                mode = "n";
                key = "<leader>gb";
                action = "<cmd>GitConflictChooseBoth<CR>";
                options.desc = "Accept both";
              }
              {
                mode = "n";
                key = "<leader>gn";
                action = "<cmd>GitConflictChooseNone<CR>";
                options.desc = "Reject both";
              }
              {
                mode = "n";
                key = "]x";
                action = "<cmd>GitConflictNextConflict<CR>";
                options.desc = "Next conflict";
              }
              {
                mode = "n";
                key = "[x";
                action = "<cmd>GitConflictPrevConflict<CR>";
                options.desc = "Prev conflict";
              }
              {
                mode = "n";
                key = "<leader>gd";
                action = "<cmd>DiffviewOpen<CR>";
                options.desc = "Diffview (3-way merge)";
              }

              # VISUAL - indentation
              {
                mode = "v";
                key = "<TAB>";
                action = ">gv";
                options.desc = "Indent selection";
              }
              {
                mode = "v";
                key = "U";
                action = "<C-r>";
                options.desc = "Redo";
              }
              {
                mode = "v";
                key = "=";
                action = "<cmd>lua require('conform').format()<CR>";
                options.desc = "Format selection";
              }
              {
                mode = [
                  "x"
                  "o"
                ];
                key = "af";
                action.__raw = ''function() require("nvim-treesitter-textobjects.select").select_textobject("@function.outer", "textobjects") end'';
                options.desc = "Around function";
              }
              {
                mode = [
                  "x"
                  "o"
                ];
                key = "if";
                action.__raw = ''function() require("nvim-treesitter-textobjects.select").select_textobject("@function.inner", "textobjects") end'';
                options.desc = "Inside function";
              }
              {
                mode = [
                  "x"
                  "o"
                ];
                key = "ac";
                action.__raw = ''function() require("nvim-treesitter-textobjects.select").select_textobject("@class.outer", "textobjects") end'';
                options.desc = "Around class";
              }
              {
                mode = [
                  "x"
                  "o"
                ];
                key = "ic";
                action.__raw = ''function() require("nvim-treesitter-textobjects.select").select_textobject("@class.inner", "textobjects") end'';
                options.desc = "Inside class";
              }

              # VISUAL BLOCK - void deletes
              {
                mode = "x";
                key = "d";
                action = "\"_d";
              }
              {
                mode = "x";
                key = "dd";
                action = "\"_dd";
              }
              {
                mode = "x";
                key = "D";
                action = "\"_D";
              }
              {
                mode = "x";
                key = "x";
                action = "\"_x";
              }
              {
                mode = "x";
                key = "X";
                action = "\"_X";
              }
              {
                mode = "x";
                key = "s";
                action = "\"_s";
              }
              {
                mode = "x";
                key = "S";
                action = "\"_S";
              }
              {
                mode = "x";
                key = "gx";
                action = "\"_gx";
              }
              {
                mode = "x";
                key = "p";
                action = "P";
                options.desc = "Paste without yanking replaced text";
              }
              {
                mode = "x";
                key = "P";
                action = "p";
                options.desc = "Paste and yank replaced text";
              }

              # TERMINAL
              {
                mode = "t";
                key = "<C-Esc>";
                action = "<C-\\><C-n>";
                options.desc = "Exit terminal mode";
              }
            ];

            userCommands = {
              Keymaps = {
                bar = false;
                command = "Telescope keymaps";
              };
              MD = {
                bar = false;
                command = "RenderMarkdown toggle";
              };
              LspRestart = {
                bar = false;
                command = /* lua */ ''
                  lua << EOF
                  local bufnr = vim.api.nvim_get_current_buf()
                  local clients = vim.lsp.get_clients({ bufnr = bufnr })
                  if #clients == 0 then
                    vim.notify("No LSP clients attached to this buffer", vim.log.levels.WARN)
                    return
                  end
                  for _, client in ipairs(clients) do
                    local name = client.name
                    local config = client.config
                    vim.lsp.stop_client(client.id, true)
                    vim.defer_fn(function()
                      vim.lsp.start(config, { bufnr = bufnr })
                      vim.notify("Restarted LSP: " .. name, vim.log.levels.INFO)
                    end, 200)
                  end
                  EOF
                '';
              };
            };

            extraConfigLua = /* lua */ ''
              -- ── TREESITTER EXTRAS ────────────────────────────────────
              vim.api.nvim_set_hl(0, "@type", { link = "Keyword" })
              vim.filetype.add({ extension = { jison = "jison", jisonlex = "jisonlex" } })
              vim.treesitter.language.register("javascript", "jison")
              vim.treesitter.language.register("javascript", "jisonlex")

              -- ── COKELINE ─────────────────────────────────────────────
              local get_hex = require("cokeline.hlgroups").get_hl_attr
              local yellow = vim.g.terminal_color_3
              require("lazyjj").setup({})
              require("cokeline").setup({
              	default_hl = {
              		fg = function(buffer)
              			return buffer.is_focused and get_hex("Normal", "fg") or get_hex("Comment", "fg")
              		end,
              		bg = function()
              			return get_hex("ColorColumn", "bg")
              		end,
              	},
              	sidebar = {
              		filetype = { "NvimTree", "neo-tree" },
              		components = {
              			{
              				text = function(buf)
              					return buf.filetype
              				end,
              				fg = yellow,
              				bg = function()
              					return get_hex("NvimTreeNormal", "bg")
              				end,
              				bold = true,
              			},
              		},
              	},
              })

              -- close current buffer
              vim.keymap.set("n", "<leader>q", function()
              	local target_buffer = require("cokeline.buffers").get_current()
              	if not target_buffer then
              		print("Current buffer not found")
              		return
              	end
              	target_buffer:delete()
              end, { desc = "Close buffer" })

              -- LSP Diagnostics
              vim.diagnostic.config({
              	virtual_text = {
              		format = function(diagnostic)
              			local msg = diagnostic.message
              			local severity_map = {
              				[vim.diagnostic.severity.ERROR] = "Error",
              				[vim.diagnostic.severity.WARN] = "Warning",
              				[vim.diagnostic.severity.INFO] = "Info",
              				[vim.diagnostic.severity.HINT] = "Hint",
              			}

              			local severity_label = severity_map[diagnostic.severity] or "Other"

              			-- Show full message if short
              			if #msg < 50 then
              				return string.format("%s: %s", severity_label, msg)
              			end

              			-- Otherwise just show severity
              			return severity_label
              		end,
              	},
              	signs = true,
              	underline = true,
              	update_in_insert = false,
              	severity_sort = true,
              })

              -- Optional: Configure LSP hover to be more readable
              vim.lsp.handlers["textDocument/hover"] = vim.lsp.with(vim.lsp.handlers.hover, {
              	border = "rounded",
              })

              vim.lsp.handlers["textDocument/signatureHelp"] = vim.lsp.with(vim.lsp.handlers.signature_help, {
              	border = "rounded",
              })
              vim.lsp.config("roslyn", {
              	settings = {
              		["csharp|completion"] = {
              			dotnet_show_completion_items_from_unimported_namespaces = true,
              		},
              		["csharp|background_analysis"] = {
              			dotnet_analyzer_diagnostics_scope = "openFiles",
              			dotnet_compiler_diagnostics_scope = "openFiles",
              		},
              	},
              })

              require("nvim.sfx_player").setup({})

              -- workaround: stop playback if the popup is closed with :close or <C-w>o
              vim.api.nvim_create_autocmd("BufWipeout", {
              	callback = function(ev)
              		if vim.bo[ev.buf].filetype == "sfx_player" then
              			vim.schedule(function()
              				require("nvim.sfx_player").close()
              			end)
              		end
              	end,
              })
            '';
          };
        };

      /*
        home-static = { pkgs, lib, config, ... }: {
          programs.neovim = {
            enable = true;
        	  defaultEditor = true;
        	};

          home.file.".config/nvim".source = inputs.nvim-conf;
        };
      */
    in
    {
      imports = [
        self.nixosModules.nvim-unity
        self.nixosModules.nvim-agents
      ];

      home-manager.users.${username} = home;
      #home-manager.users.${username} = home-static;
    };
}
