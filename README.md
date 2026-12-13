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

## Quickstart

Start on a clean Ubuntu 24.04 host with Workshop and LXD installed, an SSH
agent holding your identity, and a GnuPG agent (`gpgconf --launch gpg-agent`).
From each SDK source tree, stage the locally tried artifact:

```bash
(cd gpg && sdkcraft try)
(cd git-identity && sdkcraft try)
```

Then define the workshop:

```yaml
# workshop.yaml
name: identity
base: ubuntu@24.04
sdks:
  - name: try-gpg
  - name: try-git-identity
  - name: system
    slots:
      gpg-agent:
        interface: tunnel
        endpoint: $XDG_RUNTIME_DIR/gnupg/S.gpg-agent.extra
```

The `try-` prefix belongs in `sdks:` only: connections use the underlying
`gpg` and `git-identity` names. A published workshop lists `gpg` and
`git-identity` with a `channel` instead.

On the host, check the restricted agent socket with
`gpgconf --list-dirs agent-extra-socket` and replace the slot endpoint if it
differs. Launch, then connect the two capabilities separately:

```bash
workshop launch
workshop connect identity/gpg:gpg-agent identity/system:gpg-agent
workshop connect identity/git-identity:ssh-agent
```

Neither connection is automatic. Check them with
`workshop connections --all`; remove either with `workshop disconnect`.
OpenPGP signing and SSH authentication are independent: enable, use, and
disconnect each on its own. See the independence matrix below.

## Reference workshop (published)

```yaml
# workshop.yaml
name: identity
base: ubuntu@24.04
sdks:
  - name: gpg
    channel: latest/stable
  - name: git-identity
    channel: latest/stable
  - name: system
    slots:
      gpg-agent:
        interface: tunnel
        endpoint: $XDG_RUNTIME_DIR/gnupg/S.gpg-agent.extra
```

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

## OpenPGP commit signing

The `gpg` SDK reaches the host's GnuPG agent through its restricted extra
socket. The private signing key stays on the host; the workshop gets only the
public certificate. Select an existing key by fingerprint on the host and
export its certificate into the project:

```bash
gpg --list-secret-keys --with-colons | awk -F: '$1 == "fpr" { print $10 }'
gpg --armor --export YOUR_FINGERPRINT > signing-key.asc
```

Connect the GnuPG tunnel as shown above, then import the certificate and tell
Git which key to sign with:

```bash
workshop exec -- gpg --batch --import /project/signing-key.asc
workshop exec -- bash -lc 'git config --global user.signingkey YOUR_FINGERPRINT'
```

Commits stay unsigned until you ask for a signature:

```bash
workshop exec -- bash -lc 'cd /project/repo && git commit -S -m "signed change"'
```

Use `-S` on each commit, or opt in to signing every commit:

```bash
workshop exec -- bash -lc 'git config --global commit.gpgsign true'
```

A requested signature has no fallback: if the signing key cannot be reached,
the commit fails and no unsigned commit is created. The SDK never switches to
another key or signature format. If the key is locked, the usual passphrase
prompt appears on the host, not inside the workshop.

Signing works with the SSH agent disconnected, and SSH pushes work with the
GnuPG tunnel disconnected. Set `gpg.format` only if you deliberately use a
non-default signing format; see SSH commit signing below.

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

## SSH commit signing (opt-in)

Git can also sign commits with an SSH key through the same agent connection.
This is a separate signature format from OpenPGP, with no automatic key
selection and no switching between the two. Select the SSH public key
explicitly, inside the workshop:

```bash
workshop exec -- bash -lc 'git config --global gpg.format ssh'
workshop exec -- bash -lc 'git config --global user.signingkey ~/.ssh/id_ed25519.pub'
```

Use `-S` or set `commit.gpgsign true` as for OpenPGP. Signing uses the identity
the host agent holds for that public key; the private key never enters the
workshop. Opt in only when your forge and agent support SSH signatures. To go
back to OpenPGP, set `gpg.format` back to `openpgp` (or unset it) and select a
GnuPG fingerprint again.

## Independence

| Capability | Needs the GnuPG tunnel | Needs the SSH agent |
|------------|------------------------|---------------------|
| Author identity and local Git | no | no |
| OpenPGP commit signing | yes | no |
| SSH remote authentication | no | yes |
| SSH commit signing (opt-in) | no | yes |

These are separate capabilities, not a chain. Signing works with the SSH agent
disconnected; pushing works with the GnuPG tunnel disconnected.

## Refresh and persistence

A refresh replaces the workshop filesystem. The SDK saves and restores only:

- the workshop-global author name and email;
- the signing format, selected signing key, and an explicit `commit.gpgsign`
  choice, including `false`;
- the selected OpenPGP public certificate, reimported after GnuPG setup;
- the host keys verified inside the workshop (`~/.ssh/known_hosts`).

It does not save private keys, passphrases, agent sockets, the GnuPG home,
whole Git or SSH configuration files, or anything from the host. Manual agent
connections survive a refresh while both endpoints stay the same.

After a refresh, `workshop connections --all` shows the connections, the
author and signing settings are effective again, and signing and pushing work
without re-importing the certificate or re-verifying the server. A first
launch with no saved state is Ready and behaves normally.

## Disconnected agents

Either agent may be disconnected, including at launch. The workshop remains
Ready, Git still works locally, and the author identity is still usable.
Operations that need a disconnected capability fail until it is connected
again. A requested signature fails closed: it never becomes an unsigned commit
and never switches to another key or format.

Health distinguishes an empty connected SSH agent (healthy) from an agent
socket that is present but unreachable or stalled (Waiting). Check what the
agent offers with `ssh-add -l`.

## Privacy

Connecting the agent lets **any** process in the workshop ask the host agent
to authenticate with its identities, not only this SDK. Connect only
workshops you trust, disconnect the plug when you finish, and disconnect it
before handing the workshop to an autonomous agent. The private keys remain
on the host.

## Plugs (resources this SDK consumes)

- `ssh-agent` (`ssh-agent`): exposes the host's SSH agent through a proxy
  socket and sets `SSH_AUTH_SOCK`; connect it manually as shown above.
