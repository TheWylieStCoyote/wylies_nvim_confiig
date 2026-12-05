-- C/C++ Development Configuration
-- LSP, debugging, formatting, and build system support

-- Skip entire C/C++ config if no C compiler is installed
if vim.fn.executable("gcc") ~= 1 and vim.fn.executable("clang") ~= 1 then
  return {}
end

return {
  -- TreeSitter parsers for C/C++ and build systems
  {
    "nvim-treesitter/nvim-treesitter",
    opts = function(_, opts)
      vim.list_extend(opts.ensure_installed or {}, {
        "c",
        "cpp",
        "cmake",
        "make",
        "meson",
      })
    end,
  },

  -- Mason: ensure C++ tools are installed
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      vim.list_extend(opts.ensure_installed or {}, {
        "clangd",
        "clang-format",
        "codelldb",
      })
    end,
  },

  -- clangd LSP configuration
  {
    "neovim/nvim-lspconfig",
    init = function()
      -- Dim code in inactive preprocessor branches but keep its syntax colours.
      require("config.clangd_inactive").setup()
    end,
    opts = {
      setup = {
        -- Point clangd at a compile_commands.json inside a hidden build directory.
        -- vim.lsp.config has no on_new_config hook, so wrap the final `cmd` list
        -- (after other files, e.g. cuda.lua, have extended it) in a cmd function
        -- that sees the resolved root_dir. Per-project flags can still go in .clangd.
        clangd = function(_, sopts)
          local args = sopts.cmd
          sopts.cmd = function(dispatchers, config)
            local cmd = vim.deepcopy(args)
            for _, dir in ipairs({ ".build", ".cmake-build", ".clangd-build" }) do
              local build = config.root_dir and (config.root_dir .. "/" .. dir) or nil
              if build and vim.fn.filereadable(build .. "/compile_commands.json") == 1 then
                table.insert(cmd, 2, "--compile-commands-dir=" .. build)
                break
              end
            end
            return vim.lsp.rpc.start(cmd, dispatchers, {
              cwd = config.cmd_cwd,
              env = config.cmd_env,
              detached = config.detached,
            })
          end
        end,
      },
      servers = {
        clangd = {
          cmd = {
            "clangd",
            "--background-index",
            "--clang-tidy",
            "--header-insertion=iwyu",
            "--completion-style=detailed",
            "--function-arg-placeholders",
            "--fallback-style=llvm",
            "--query-driver=/usr/bin/g++*,/usr/bin/gcc*,/usr/bin/c++,/usr/bin/cc,/usr/bin/clang++-*,/usr/bin/clang-[0-9]*,/usr/bin/arm-none-eabi-g++,/usr/bin/arm-none-eabi-gcc",
          },
          init_options = {
            usePlaceholders = true,
            completeUnimported = true,
            clangdFileStatus = true,
          },
          keys = {
            { "<leader>ch", "<cmd>ClangdSwitchSourceHeader<cr>", desc = "Switch Source/Header (C/C++)" },
          },
        },
      },
    },
  },

  -- clangd extensions for enhanced features
  {
    "p00f/clangd_extensions.nvim",
    lazy = true,
    ft = { "c", "cpp", "objc", "objcpp", "cuda", "proto" },
    opts = {
      inlay_hints = {
        inline = false,
      },
      ast = {
        role_icons = {
          type = "",
          declaration = "",
          expression = "",
          specifier = "",
          statement = "",
          ["template argument"] = "",
        },
        kind_icons = {
          Compound = "",
          Recovery = "",
          TranslationUnit = "",
          PackExpansion = "",
          TemplateTypeParm = "",
          TemplateTemplateParm = "",
          TemplateParamObject = "",
        },
      },
    },
    keys = {
      {
        "<leader>ci",
        "<cmd>ClangdSymbolInfo<cr>",
        desc = "Symbol Info",
        ft = { "c", "cpp", "objc", "objcpp", "cuda", "proto" },
      },
      {
        "<leader>ct",
        "<cmd>ClangdTypeHierarchy<cr>",
        desc = "Type Hierarchy",
        ft = { "c", "cpp", "objc", "objcpp", "cuda", "proto" },
      },
      {
        "<leader>cu",
        "<cmd>ClangdMemoryUsage<cr>",
        desc = "Memory Usage",
        ft = { "c", "cpp", "objc", "objcpp", "cuda", "proto" },
      },
      { "<leader>ca", "<cmd>ClangdAST<cr>", desc = "View AST", ft = { "c", "cpp", "objc", "objcpp", "cuda", "proto" } },
    },
  },

  -- Code formatting with clang-format
  {
    "stevearc/conform.nvim",
    opts = {
      formatters_by_ft = {
        c = { "clang-format" },
        cpp = { "clang-format" },
      },
    },
  },

  -- CMake tools
  {
    "Civitasv/cmake-tools.nvim",
    lazy = true,
    ft = { "cmake" },
    dependencies = { "nvim-lua/plenary.nvim" },
    opts = {
      cmake_build_directory = "build/${variant:buildType}",
      cmake_generate_options = { "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON" },
      cmake_soft_link_compile_commands = true,
      cmake_regenerate_on_save = true,
      cmake_build_options = { "-j8" },
      cmake_console_size = 15,
      cmake_show_console = "only_on_error",
    },
    keys = {
      { "<leader>cmg", "<cmd>CMakeGenerate<cr>", desc = "CMake Generate" },
      { "<leader>cmb", "<cmd>CMakeBuild<cr>", desc = "CMake Build" },
      { "<leader>cmr", "<cmd>CMakeRun<cr>", desc = "CMake Run" },
      { "<leader>cmd", "<cmd>CMakeDebug<cr>", desc = "CMake Debug" },
      { "<leader>cms", "<cmd>CMakeSelectBuildType<cr>", desc = "CMake Select Build Type" },
      { "<leader>cmq", "<cmd>CMakeClose<cr>", desc = "CMake Close" },
      { "<leader>cmC", "<cmd>CMakeClean<cr>", desc = "CMake Clean" },
      { "<leader>cmt", "<cmd>CMakeSelectBuildTarget<cr>", desc = "CMake Select Target" },
      { "<leader>cmT", "<cmd>CMakeSelectLaunchTarget<cr>", desc = "CMake Select Launch Target" },
      { "<leader>cmS", "<cmd>CMakeSettings<cr>", desc = "CMake Settings" },
    },
  },

  -- C/C++ debug configuration (extends centralized DAP)
  {
    "mfussenegger/nvim-dap",
    optional = true,
    config = function()
      local dap = require("dap")

      -- Only configure once
      if dap.adapters.codelldb then
        return
      end

      -- codelldb adapter configuration
      dap.adapters.codelldb = {
        type = "server",
        port = "${port}",
        executable = {
          command = vim.fn.stdpath("data") .. "/mason/bin/codelldb",
          args = { "--port", "${port}" },
        },
      }

      -- C/C++ debug configurations
      dap.configurations.cpp = {
        {
          name = "Launch file",
          type = "codelldb",
          request = "launch",
          program = function()
            return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/build/", "file")
          end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
        },
        {
          name = "Launch with arguments",
          type = "codelldb",
          request = "launch",
          program = function()
            return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. "/build/", "file")
          end,
          args = function()
            local args_string = vim.fn.input("Arguments: ")
            return vim.split(args_string, " ")
          end,
          cwd = "${workspaceFolder}",
          stopOnEntry = false,
        },
        {
          name = "Attach to process",
          type = "codelldb",
          request = "attach",
          pid = function()
            return require("dap.utils").pick_process()
          end,
          cwd = "${workspaceFolder}",
        },
      }
      dap.configurations.c = dap.configurations.cpp
    end,
  },

  -- C/C++ specific keybindings
  {
    "neovim/nvim-lspconfig",
    opts = function()
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "c", "cpp" },
        callback = function(event)
          local map = function(keys, func, desc)
            vim.keymap.set("n", keys, func, { buffer = event.buf, desc = "C/C++: " .. desc })
          end

          -- Compile current file
          map("<leader>cc", function()
            local file = vim.fn.expand("%")
            local out = vim.fn.expand("%:r")
            local compiler = vim.fn.expand("%:e") == "cpp" and "g++" or "gcc"
            vim.cmd("split | terminal " .. compiler .. " -g -o " .. out .. " " .. file)
          end, "Compile File")

          map("<leader>cR", function()
            local out = vim.fn.expand("%:r")
            vim.cmd("split | terminal ./" .. out)
          end, "Run Compiled")

          -- Make commands
          map("<leader>cM", "<cmd>split | terminal make<cr>", "Make")
          map("<leader>cmc", "<cmd>split | terminal make clean<cr>", "Make Clean")
        end,
      })
    end,
  },
}
