-- JDTLS is deliberately started here, not by mason-lspconfig.
if require('kickstart.largefile').is_large(0) or vim.bo.buftype ~= '' then
  return
end
if vim.fn.executable 'jdtls' ~= 1 then
  vim.notify('JDTLS is not available yet. Install it with Mason, then reopen the Java buffer.', vim.log.levels.WARN)
  return
end

local jdtls = require 'jdtls'
local root = vim.fs.root(0, { 'mvnw', 'gradlew', 'settings.gradle', 'settings.gradle.kts', '.git' })
  or vim.fs.root(0, { 'pom.xml', 'build.gradle', 'build.gradle.kts', 'build.xml' })
  or vim.fs.dirname(vim.api.nvim_buf_get_name(0))
  or vim.uv.cwd()
root = vim.uv.fs_realpath(root) or vim.fs.normalize(root)
-- Equal project basenames must not share an Eclipse workspace; cwd is not project identity.
local project_name = (vim.fs.basename(root) or 'root') .. '-' .. vim.fn.sha256(root):sub(1, 12)
local workspace_dir = vim.fs.joinpath(vim.fn.stdpath 'data', 'jdtls-workspace', project_name)
vim.fn.mkdir(workspace_dir, 'p')

local mason_share = vim.fs.joinpath(vim.fn.stdpath 'data', 'mason', 'share')
local bundles, seen = {}, {}
local function add_bundle(path)
  if vim.fn.filereadable(path) ~= 1 then
    return
  end
  local real = vim.uv.fs_realpath(path) or path
  if not seen[real] then
    bundles[#bundles + 1] = path
    seen[real] = true
  end
end
add_bundle(vim.fs.joinpath(mason_share, 'java-debug-adapter', 'com.microsoft.java.debug.plugin.jar'))
for _, path in ipairs(vim.fn.glob(vim.fs.joinpath(mason_share, 'java-test', '*.jar'), false, true)) do
  local name = vim.fs.basename(path)
  if name ~= 'com.microsoft.java.test.runner-jar-with-dependencies.jar' and name ~= 'jacocoagent.jar' then
    add_bundle(path)
  end
end

-- The launcher selects Java through JAVA_HOME/PATH and knows the installed JAR layout.
local cmd = { 'jdtls', '--jvm-arg=-Xmx4g' }
local lombok = vim.fs.joinpath(mason_share, 'jdtls', 'lombok.jar')
if vim.fn.filereadable(lombok) == 1 then
  cmd[#cmd + 1] = '--jvm-arg=-javaagent:' .. lombok
end
vim.list_extend(cmd, { '-data', workspace_dir })

local config = {
  cmd = cmd,
  root_dir = root,

  -- Here you can configure eclipse.jdt.ls specific settings
  -- See https://github.com/eclipse/eclipse.jdt.ls/wiki/Running-the-JAVA-LS-server-from-the-command-line#initialize-request
  settings = {
    java = {
      eclipse = {
        downloadSources = true,
      },
      configuration = {
        updateBuildConfiguration = 'interactive',
        -- Optional project JDK; do not assume the launcher's current JDK is Java 21.
        runtimes = vim.env.JAVA_21_HOME and {
          { name = 'JavaSE-21', path = vim.env.JAVA_21_HOME },
        } or nil,
      },
      maven = {
        downloadSources = true,
      },
      implementationsCodeLens = {
        enabled = true,
      },
      referencesCodeLens = {
        enabled = true,
      },
      references = {
        includeDecompiledSources = true,
      },
      signatureHelp = { enabled = true },
      format = {
        enabled = true,
        -- Formatting works by default, but you can refer to a specific file/URL if you choose
        -- settings = {
        --   url = "https://github.com/google/styleguide/blob/gh-pages/intellij-java-google-style.xml",
        --   profile = "GoogleStyle",
        -- },
      },
      completion = {
        favoriteStaticMembers = {
          'org.hamcrest.MatcherAssert.assertThat',
          'org.hamcrest.Matchers.*',
          'org.hamcrest.CoreMatchers.*',
          'org.junit.jupiter.api.Assertions.*',
          'java.util.Objects.requireNonNull',
          'java.util.Objects.requireNonNullElse',
          'org.mockito.Mockito.*',
        },
        importOrder = {
          'java',
          'javax',
          'com',
          'org',
        },
      },
      sources = {
        organizeImports = {
          starThreshold = 9999,
          staticStarThreshold = 9999,
        },
      },
      codeGeneration = {
        toString = {
          template = '${object.className}{${member.name()}=${member.value}, ${otherMembers}}',
        },
        useBlocks = true,
      },
    },
  },
  capabilities = require('blink.cmp').get_lsp_capabilities(),
  init_options = {
    -- References the bundles defined above to support Debugging and Unit Testing
    bundles = bundles,
    extendedClientCapabilities = jdtls.extendedClientCapabilities,
  },
}

-- Needed for debugging
config.on_attach = function()
  jdtls.setup_dap { hotcodereplace = 'auto' }
  require('jdtls.dap').setup_dap_main_class_configs()
end

-- This starts a new client & server, or attaches to an existing client & server based on the `root_dir`.
jdtls.start_or_attach(config)
