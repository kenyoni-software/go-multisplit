#!/bin/bash
set -euo pipefail
set -x

# Parse the go directive directly so this works even when the installed Go
# version is older than the one required by go.mod (e.g. GOTOOLCHAIN=local).
GO_VERSION=$(awk '$1 == "go" { print $2; exit }' go.mod)
if [[ -z "$GO_VERSION" ]]; then
  echo "Could not determine Go version from go.mod" >&2
  exit 1
fi
# Resolve latest patch version if only major.minor is specified
if [[ "$GO_VERSION" =~ ^[0-9]+\.[0-9]+$ ]]; then
  GO_VERSION=$(
    curl -fsSL 'https://go.dev/dl/?mode=json&include=all' |
      grep -oE '"version": "go'"$GO_VERSION"'\.[0-9]+"' |
      sed -E 's/.*go([0-9]+\.[0-9]+\.[0-9]+).*/\1/' |
      sort -V |
      tail -1
  )
fi

echo "Installing Go $GO_VERSION"
go install "golang.org/dl/go${GO_VERSION}@latest"
"go${GO_VERSION}" download
if [[ ! -x "$HOME/sdk/go${GO_VERSION}/bin/go" ]]; then
  echo "Go ${GO_VERSION} was not downloaded to $HOME/sdk/go${GO_VERSION}" >&2
  exit 1
fi
# The base image ships /usr/local/go as a directory, so ln alone would create
# the symlink inside it instead of replacing it.
sudo rm -rf /usr/local/go
sudo ln -s "$HOME/sdk/go${GO_VERSION}" /usr/local/go
export PATH="/usr/local/go/bin:$HOME/go/bin:$HOME/.local/bin:$PATH"
go version

# build custom golangci-lint
echo "Installing golangci-lint"
mkdir -p "$HOME/.local/bin"
LINT_TMP=$(mktemp -d)
trap 'rm -rf "$LINT_TMP"' EXIT
curl -sSfL https://raw.githubusercontent.com/golangci/golangci-lint/HEAD/install.sh | sh -s -- -b "$LINT_TMP/bootstrap" latest
echo "Building custom golangci-lint"
"$LINT_TMP/bootstrap/golangci-lint" custom --destination "$LINT_TMP/build" --name golangci-lint
install -m 755 "$LINT_TMP/build/golangci-lint" "$HOME/.local/bin/.golangci-lint.new"
mv -f "$HOME/.local/bin/.golangci-lint.new" "$HOME/.local/bin/golangci-lint"
"$HOME/.local/bin/golangci-lint" version

# install Go debug packages
sudo apt update
sudo apt install -y graphviz
