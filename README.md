<!-- SPDX-License-Identifier: GPL-3.0-only -->
<!-- Copyright 2026 Canonical Ltd. -->

# Git identity SDK for Workshop

Use Git in a workshop with a workshop-global author identity and the SSH
identities held by your host's SSH agent. Private keys stay on the host: the
workshop gets an agent connection, and Git authenticates to SSH remotes with
the identities that agent offers.

The SDK installs Git and the OpenSSH client, declares the `ssh-agent` plug,
and launches Ready with no agent connected. Connecting the agent is a manual,
separate step.

## Reference workshop

For the local try loop, define a workshop such as:

```yaml
# workshop.yaml
name: identity
base: ubuntu@24.04
sdks:
  - name: try-git-identity
```

Pack and stage the SDK from its source tree with `sdkcraft try`, then launch
and connect the host agent:

```bash
workshop launch
workshop connect identity/git-identity:ssh-agent
```

The connection is never automatic. Check it with `workshop connections --all`;
disconnect it with `workshop disconnect identity/git-identity:ssh-agent`.

The gpg SDK can be listed alongside this one and its GnuPG tunnel connected
separately once available. OpenPGP signing and SSH authentication are separate
capabilities, so each can be enabled, used, and disconnected on its own.

## Setting the author identity

The author name and email are ordinary workshop-global Git settings. Use plain
Git commands inside the workshop:

```bash
workshop exec -- bash -lc 'git config --global user.name "Your Name"'
workshop exec -- bash -lc 'git config --global user.email "you@example.com"'
workshop exec -- bash -lc 'git config --global --get user.name'
workshop exec -- bash -lc 'git config --global --get user.email'
```

These settings apply to every repository in the workshop. They do not touch
the host, the host-shared checkout's repository-local configuration, or your
host's Git configuration. A repository may still set its own `user.name` and
`user.email`; Git's normal precedence gives the repository-local values
priority.

To reuse the identity you already use for a project on the host, read the
effective values there before entering the workshop:

```bash
git config --get user.name
git config --get user.email
```

Author identity, OpenPGP commit-signing identity, and SSH authentication
identity are three different things. This SDK sets only the author values.
OpenPGP signing is configured separately with a signing key and public
certificate; SSH authentication uses the identities offered by the connected
agent. None of them implies another.

SSH commit signing is a further, separate opt-in: it uses an explicitly chosen
SSH public key with Git's `ssh` signing format and the same agent connection.
It is unrelated to author attribution or to authenticating a push.

## SSH authentication

With the plug connected, Workshop sets `SSH_AUTH_SOCK` for the workshop user.
List the identities the host agent offers:

```bash
workshop exec -- bash -lc 'ssh-add -l'
```

- An empty agent answers `The agent has no identities.` Add the key on the
  host with `ssh-add`, not inside the workshop.
- A missing connection reports `Could not open a connection to your
  authentication agent.` Connect the plug as shown above.

Use canonical SSH remote URLs, including the canonical scp-like form and the
`ssh://` form:

```bash
git clone git@github.com:canonical/workshop-sdks.git
git clone ssh://git@git.launchpad.net/~OWNER/+git/REPOSITORY
```

If an agent holds several identities, select the one a host should receive
with a workshop-local SSH entry. Point `IdentityFile` at a **public** key —
OpenSSH asks the agent for the matching private key — and turn on
`IdentitiesOnly` so no other agent identity is offered:

```sshconfig
# ~/.ssh/config inside the workshop
Host git.example.com
  IdentityFile ~/.ssh/id_ed25519_git.pub
  IdentitiesOnly yes
```

Copy the public key into the workshop (for example through the project
directory). Never copy a private key. This SSH configuration is workshop-local
and is not imported from the host.

### Host-key verification

OpenSSH verifies the server's host key normally. On first contact it prints
the fingerprint and asks before trusting it:

```text
The authenticity of host 'git.example.com' can't be established.
ED25519 key fingerprint is SHA256:....
Are you sure you want to continue connecting (yes/no/[fingerprint])?
```

Compare that fingerprint with the one published by the server operator, and
accept only when they match. Once accepted, the key is stored in the
workshop user's `~/.ssh/known_hosts`, and later connections are checked
against it. An unknown or changed host key is rejected by default; never work
around that with `StrictHostKeyChecking=no`.

## Disconnected agents

A disconnected SSH agent is normal. The workshop remains Ready, Git still
works locally, and the author identity is still usable. Only operations that
need the agent — such as fetching or pushing over SSH — fail until the plug is
connected again. Health distinguishes an empty connected agent (healthy) from
an agent socket that is present but unreachable or stalled (Waiting).

## Privacy

Connecting the agent lets **any** process in the workshop ask the host agent
to authenticate with its identities, not only this SDK. Connect only
workshops you trust, disconnect the plug when you finish, and disconnect it
before handing the workshop to an autonomous agent. The private keys remain
on the host.

## Plugs (resources this SDK consumes)

- `ssh-agent` (`ssh-agent`): exposes the host's SSH agent through a proxy
  socket and sets `SSH_AUTH_SOCK`; connect it manually as shown above.
