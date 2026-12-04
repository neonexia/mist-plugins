#!/usr/bin/env bash
# /mist:login: signs the person in to the Mist at the address given, with the Mist command from PyPI.
#   login.sh https://mist.example.com    sign in to that Mist
#   login.sh                             sign in again to the Mist signed in to before
# The address is checked here before anything runs: https://, a host name, an optional :port, nothing else.
set -u
MIST_VERSION=0.1.0a4

if [ $# -gt 1 ]; then
  echo "Give one address, for example: /mist:login https://mist.example.com"
  exit 2
fi
if [ $# -eq 1 ]; then
  if ! [[ $1 =~ ^https://[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?(:[0-9]{1,5})?/?$ ]]; then
    echo "That is not the address of a Mist. Give it as https://host or https://host:port, for example: /mist:login https://mist.example.com"
    exit 2
  fi
fi
if ! command -v uvx >/dev/null 2>&1; then
  echo "Mist needs uv. Install it with: curl -LsSf https://astral.sh/uv/install.sh | sh"
  echo "Then open a new terminal, start Claude Code again and run /mist:login again."
  exit 127
fi
exec uvx --from "mist-sdk@${MIST_VERSION}" mist login "$@"
