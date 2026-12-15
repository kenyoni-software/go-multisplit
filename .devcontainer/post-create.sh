#!/bin/bash
set -ex

./.devcontainer/install-go.sh

# download go modules
go mod download

# download go modules
go mod download
cd golangci-plugin
go mod download
cd ../
