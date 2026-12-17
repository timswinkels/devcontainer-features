#!/bin/bash

# Scenario 'pinned_version_with_v' in scenarios.json.

set -e

source dev-container-features-test-lib

check "reports NVIM v0.11.7" bash -c '[ "$(nvim --version | head -n 1)" = "NVIM v0.11.7" ]'
check "runtime resolves" bash -c 'rt="$(nvim --headless +"lua io.write(vim.env.VIMRUNTIME)" +qa)" && [ -d "$rt/lua/vim" ]'
check "bundled parsers load" bash -c 'nvim --headless +"lua if #vim.api.nvim_get_runtime_file([[parser/vimdoc.so]], false) == 0 then vim.cmd.cquit() end" +qa'
check "install owned by root" bash -c '[ -z "$(find /opt/nvim \( ! -user root -o ! -group root \) -print -quit)" ]'

reportResults
