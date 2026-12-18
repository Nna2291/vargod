#!/usr/bin/env bash
set -Eeuo pipefail
git config core.hooksPath .githooks
echo "Git pre-commit hook is enabled from .githooks/pre-commit"
echo "To bypass it for a one-off commit, use git commit --no-verify."
