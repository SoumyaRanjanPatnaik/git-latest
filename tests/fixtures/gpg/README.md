# gpg-agent-forwarding fixture

`gpg-agent-forwarding_amd64_ubuntu@24.04.sdk` is the packed SDK from
[gpg-agent-forwarding](https://github.com/SoumyaRanjanPatnaik/gpg-agent-forwarding),
staged here because the composed spread jobs consume both
SDKs while `sdkcraft test` stages only the SDK under test. Refresh it with:

```bash
(cd /path/to/gpg-agent-forwarding && sdkcraft try)
cp ~/.local/share/workshop/try/gpg-agent-forwarding/gpg-agent-forwarding_amd64_ubuntu@24.04.sdk* .
```

The artifact contains only the SDK's hooks and service payload; GnuPG
itself is installed from the Ubuntu archive by `setup-base`.
