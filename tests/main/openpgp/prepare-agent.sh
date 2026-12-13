#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-only
# Copyright 2026 Canonical Ltd.
#
# Create a disposable GnuPG agent and signing key on the test host. The
# private key never leaves this host keyring: the workshop imports only
# public.asc and signs through the forwarded extra socket.

set -euo pipefail

# Keep the disposable private keys outside /project, which Workshop shares.
agent_home=$(mktemp -d "$HOME/.gpg-test.XXXXXX")
printf '%s\n' "$agent_home" >agent-home

# Detach every standard descriptor: a daemon that inherits the spread shell's
# stderr keeps the test session's channel open after the script exits.
gpg-agent --homedir "$agent_home" --extra-socket "$agent_home/S.extra" --daemon \
  </dev/null >/dev/null 2>"$agent_home/agent.log"
for _ in $(seq 1 50); do
  [[ -S "$agent_home/S.extra" ]] && break
  sleep 0.1
done
[[ -S "$agent_home/S.extra" ]] || {
  printf 'disposable gpg-agent did not start: %s\n' "$(cat "$agent_home/agent.log")" >&2
  exit 1
}

host_gpg=(gpg --homedir "$agent_home" --batch)
"${host_gpg[@]}" --pinentry-mode loopback --passphrase '' \
  --quick-generate-key 'Workshop Git Identity <git-identity@example.invalid>' \
  ed25519 sign never
fpr=$("${host_gpg[@]}" --with-colons --list-keys |
  awk -F: '$1 == "fpr" { print $10; exit }')
printf '%s\n' "$fpr" >fingerprint
"${host_gpg[@]}" --armor --export "$fpr" >public.asc
