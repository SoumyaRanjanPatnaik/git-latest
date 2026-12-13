# gpg fixture

`gpg_amd64_ubuntu@24.04.sdk` is the packed `gpg` SDK from
`../../../../gpg/`, staged here because the composed spread jobs consume both
SDKs while `sdkcraft test` stages only the SDK under test. Refresh it with:

```bash
(cd ../../../../gpg && sdkcraft try)
cp ~/.local/share/workshop/try/gpg/gpg_amd64_ubuntu@24.04.sdk* .
```

The artifact contains only the gpg SDK's hooks and service payload; GnuPG
itself is installed from the Ubuntu archive by `setup-base`.
