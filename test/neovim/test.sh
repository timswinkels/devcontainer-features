#!/bin/bash

# Runs against an auto-generated devcontainer.json that includes the 'neovim'
# feature with no options (version: stable).
#
# Run it locally with:
#   devcontainer features test -f neovim --skip-scenarios -i mcr.microsoft.com/devcontainers/base:ubuntu .

set -e

source dev-container-features-test-lib

check "nvim is /usr/local/bin/nvim" bash -c '[ "$(command -v nvim)" = /usr/local/bin/nvim ]'
check "nvim is a release build" bash -c 'nvim --version | head -n 1 | grep -Eq "^NVIM v[0-9]+\.[0-9]+\.[0-9]+$"'
check "runtime resolves" bash -c 'rt="$(nvim --headless +"lua io.write(vim.env.VIMRUNTIME)" +qa)" && [ -d "$rt/lua/vim" ] && [ -d "$rt/syntax" ]'
check "bundled parsers load" bash -c 'nvim --headless +"lua if #vim.api.nvim_get_runtime_file([[parser/vimdoc.so]], false) == 0 then vim.cmd.cquit() end" +qa'
check "install owned by root" bash -c '[ -z "$(find /opt/nvim \( ! -user root -o ! -group root \) -print -quit)" ]'
check "no cmake added" bash -c '! command -v cmake'
check "no ninja added" bash -c '! command -v ninja'

reportResults
