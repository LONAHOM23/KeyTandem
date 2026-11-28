# Contributing to KeyTandem

Build with `./scripts/build-app.sh` and run `swift test` on macOS using a Swift 6 toolchain. For a change to input switching, shortcuts, or folder bookmarks, include a focused regression test where practical.

When reporting an issue, include the KeyTandem version, macOS version, Mac architecture, input source names, and the steps to reproduce it. For input source issues, note whether macOS's **Automatically switch to a document's input source** setting is on.

If needed, collect recent switch diagnostics:

```sh
log show --last 10m --info --predicate 'subsystem == "local.omnivorous.KeyLocale" AND category == "SwitchEngine"'
```

The legacy subsystem name is intentional. Logs include app and input source identifiers, not typed text. Review them before sharing, and remove any private paths or unrelated app identifiers. Do not attach personal configuration files, backups, or signing credentials.
