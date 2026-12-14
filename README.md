<!-- SPDX-License-Identifier: GPL-3.0-only -->
<!-- Copyright 2026 Canonical Ltd. -->

# Git Latest SDK for Workshop

Install the latest stable Git available from the [Git maintainers' Ubuntu PPA](https://launchpad.net/~git-core/+archive/ubuntu/ppa)
in an Ubuntu 24.04 amd64 Workshop container. Use it on its own, or configure
author identity, SSH authentication, and commit signing as needed.

## Quickstart

From the directory containing the SDK source trees, stage `git-latest`:

```bash
(cd git-latest && sdkcraft try)
```

Add the SDK to your project's `workshop.yaml`. This example names the
workshop `git-dev`; substitute your workshop name in the connection commands
below if it differs.

```yaml
# workshop.yaml
name: git-dev
base: ubuntu@24.04
sdks:
  - name: try-git-latest
```

From your project directory, run `workshop launch` (or `workshop refresh`
for an existing workshop) and check Git:

```bash
workshop exec -- git --version
```

You can inspect repositories and clone public HTTPS remotes without
configuring an identity. Git is selected from the PPA when the SDK's base
setup runs; a refresh that reuses the base snapshot keeps the installed
version.

## Optional identity and authentication

### Set an author for commits

If the checkout mounted at `/project` already has a repository-local author,
Git uses it. To set defaults for all repositories in this workshop, use:

```bash
workshop exec -- git config --global user.name "Your Name"
workshop exec -- git config --global user.email "you@example.com"
workshop exec -- git -C /project var GIT_AUTHOR_IDENT
```

Repository-local settings take precedence. The workshop-global settings do
not change the host's global Git configuration. Author identity, commit-signing
identity, and SSH authentication are configured independently.

### Enable SSH pulls and pushes

Stage the SSH SDK with `(cd ssh-client && sdkcraft try)`, add `try-ssh-client` to your
workshop's `sdks:` list, and run `workshop refresh`. Follow the
[SSH setup](https://github.com/SoumyaRanjanPatnaik/ssh-client#quickstart) to use a workshop-local key or manually connect
your host's agent with `workshop connect git-dev/ssh-client:ssh-agent`.

With `origin` set to an SSH URL, run
`workshop exec -- git -C /project ls-remote origin` to check remote access
before pushing. On first contact, [verify the server's host key](https://github.com/SoumyaRanjanPatnaik/ssh-client#verify-server-host-keys).

### Enable OpenPGP commit signing

Build [gpg-agent-forwarding](https://github.com/SoumyaRanjanPatnaik/gpg-agent-forwarding)
locally with `sdkcraft try` from its checkout, then find the host agent's
restricted extra socket:

```bash
gpgconf --launch gpg-agent
gpgconf --list-dirs agent-extra-socket
```

Add `try-gpg-agent-forwarding` and the `system` tunnel slot to your workshop's `sdks:` list.
Replace the example `endpoint` value with the path printed by `gpgconf`.

```yaml
sdks:
  - name: try-gpg-agent-forwarding
  - name: try-git-latest
  - name: system
    slots:
      gpg-agent:
        interface: tunnel
        endpoint: /run/user/1000/gnupg/S.gpg-agent.extra
```

From your project directory, refresh and connect the forwarding SDK's plug
to the host socket declared under `system`:

```bash
workshop refresh
workshop connect git-dev/gpg-agent-forwarding:gpg-agent git-dev/system:gpg-agent
workshop connections --all
```

The `try-` prefix belongs in `sdks:` only. The GnuPG and SSH connections are
manual and independent; you can remove either with `workshop disconnect`.

The `gpg-agent-forwarding` SDK reaches the host's GnuPG agent through its restricted extra
socket. The private signing key stays on the host; the workshop gets only the
public certificate. Select an existing key by fingerprint on the host and
export its certificate into the project:

```bash
gpg --list-secret-keys --with-colons | awk -F: '$1 == "fpr" { print $10 }'
gpg --armor --export YOUR_FINGERPRINT > signing-key.asc
```

Import the certificate and tell Git which key to sign with:

```bash
workshop exec -- gpg --batch --import /project/signing-key.asc
workshop exec -- bash -lc 'git config --global user.signingkey YOUR_FINGERPRINT'
```

Commits stay unsigned until you ask for a signature:

```bash
workshop exec -- git -C /project commit -S -m "signed change"
workshop exec -- git -C /project verify-commit HEAD
```

Use `-S` on each commit, or opt in to signing every commit:

```bash
workshop exec -- bash -lc 'git config --global commit.gpgsign true'
```

A requested signature has no fallback: if the signing key cannot be reached,
the commit fails and no unsigned commit is created. The SDK never switches to
another key or signature format. If the key is locked, the usual passphrase
prompt appears on the host, not inside the workshop.

### Enable SSH commit signing

With the SSH SDK, Git can sign commits using `ssh-keygen`. For a forwarded
agent key, select its public key explicitly inside the workshop:

```bash
workshop exec -- bash -lc 'git config --global gpg.format ssh'
workshop exec -- bash -lc 'git config --global user.signingkey ~/.ssh/id_ed25519.pub'
```

For a workshop-local key, point `user.signingkey` at the private key path
instead. Use `-S` or set `commit.gpgsign true` as for OpenPGP. To return to
OpenPGP, unset `gpg.format` or set it to `openpgp`, and select a GnuPG
fingerprint again.

## Refresh and persistence

A refresh replaces the workshop filesystem. The SDK saves and restores only:

- the workshop-global author name and email;
- the signing format, selected signing key, and an explicit `commit.gpgsign`
  choice, including `false`;
- the selected OpenPGP public certificate, reimported after GnuPG setup.

The SSH SDK preserves `known_hosts` separately.

### Migrate from `git-identity`

Workshop treats `git-latest` as a new SDK, so saved identity settings do not
transfer. Before switching, record the workshop-global settings listed above
and retain your public certificate if you use OpenPGP. Replace
`try-git-identity` with `try-git-latest`, refresh, then reapply your settings
and reimport the certificate. If your old build provided SSH forwarding,
add `ssh-client`, connect its agent plug if needed, and verify your servers'
host keys again on first contact.

## License

The SDK source is licensed under [GPL-3.0-only](COPYING).
