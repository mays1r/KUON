# KUON plugin API 1

KUON 0.3.0 loads trusted QML shipped in the verified KUON payload. There is no plugin directory under the user profile, online catalog, remote import or command field. A built-in runs in the shell process with the shell's privileges. Review it as application code.

The two reference modules are [SystemMonitor.qml](../kuon/shell/plugins/SystemMonitor.qml) and [NetworkMonitor.qml](../kuon/shell/plugins/NetworkMonitor.qml). [Settings](screenshots/plugins.png) is generated from their descriptions. [System details](screenshots/system-monitor.png) and [connection details](screenshots/network-monitor.png) use the same popup as the existing status controls.

## Register a built-in

1. Add an entry to `BUILTINS` in [plugins.py](../kuon/lib/plugins.py). Both the settings backend and UI use this catalog. Keep IDs stable across releases.
2. Add `kuon/shell/plugins/<Module>.qml` derived from [Plugin.qml](../kuon/shell/plugins/Plugin.qml). Choose an existing [icon](../kuon/shell/components/Icon.qml) or add its path there.
3. Run `python3 -B installer/inventory.py` after editing the payload. Verify that both plugin and profile changes pass `./tests/check` and `./tests/gui.py` on a disposable Arch desktop.

| Manifest field | Contract |
| --- | --- |
| `id` | Unique lower-case ID matching `[a-z][a-z0-9-]{0,47}` |
| `api`, `version` | Host API integer `1` and the module's own semantic version string |
| `module` | Local QML basename matching `[A-Z][A-Za-z0-9]*`, without a suffix |
| `icon`, `name`, `description` | Icon key and two localized pairs in Russian, English order |
| `parameters` | Ordered records with `key`, localized `title`, typed `default`, allowed `values` and a pair of `labels` per choice |

Keep parameter keys distinct from `enabled`, `position` and `move`. Use finite choices and stable types. Changing a saved schema requires migration or compatibility handling. A module version bump alone does not migrate data.

## Host and views

[Extensions.qml](../kuon/shell/services/Extensions.qml) owns one loader per registered ID. Activation requires a ready KUON session or disposable preview, a loaded profile, a compatible manifest and explicit enablement.

- The QML root declares `api: 1`, the matching `pluginId`, and two `Component` properties named `widget` and `details`. A missing file, failed load, wrong API or mismatched ID leaves that module inactive.
- The host binds `options` and `samples`, registers the instance and emits `start()`. Options update by binding. Treat them as read-only. A module can implement `onStart` and `onStop`. Do not start work in `Component.onCompleted` because the host has not validated the instance yet.
- [PluginStrip](../kuon/shell/panel/PluginStrip.qml) creates the widget on each output. Set `normalWidth` and `compactWidth` in logical pixels and provide `description` for accessibility. Use the allocated width. On very tight panels the host uses the manifest icon. The host handles input and animates the space.
- [QuickPanel](../kuon/shell/panel/QuickPanel.qml) loads `details` only while open. Its root should size vertically from its content. `settingsRoute` defaults to `plugins`. The network monitor sets `network`. Escape and outside clicks use normal panel dismissal.
- Reordering or changing sides keeps the same module instance. Views may be recreated. Keep shared data and subscriptions out of views.
- When disabled or disconnected, the host dismisses the module's popup, removes its feed requests, emits `stop()` and unloads the component. Parent resources to the instance and release any external subscriptions in `onStop`. Avoid persistent processes, independent polling loops and heavy effects.

## Shared measurements

Declare `feeds: ["system"]` or `feeds: ["network"]`. [Sampler.qml](../kuon/shell/plugins/Sampler.qml) shares a single one-shot timer across all subscribers and outputs. It schedules each active feed at its shortest requested `interval` in seconds. Built-ins allow 1, 2 or 5 seconds and default to 2. An unused feed releases its FileViews. With both plugins off the sampler is absent.

| Binding | Meaning |
| --- | --- |
| `samples?.system?.cpu?.percent` | Busy percentage between two aggregate `/proc/stat` samples, with idle and iowait excluded from busy time |
| `samples?.system?.memory` | `total`, `available` and `used` in KiB plus `percent` from `/proc/meminfo` |
| `samples?.network?.counters` | Selected interface `name`, `rx` and `tx` in bytes, `down` and `up` in bytes per second |

[Samples.js](../kuon/shell/plugins/Samples.js) chooses the lowest-metric IPv4 default route, then a connected Quickshell interface, then the sole non-loopback interface. This avoids adding a VPN and its carrier together. Rates use elapsed time and `/proc/net/dev`. UI labels convert to decimal bytes or bits per second. Handle missing values, the first sample, counter resets and changes of interface with a dash.

## Portable profile

An untouched profile needs no new file. A change goes through `Extensions.set(id, field, value)`, the existing personal settings writer and an atomic replacement of `~/.config/kuon/plugins.json`. `move` takes `-1` or `1`. The ordered list determines placement on each side.

```json
{
  "format": 1,
  "items": [
    {"id": "system", "api": 1, "enabled": false, "position": "right", "options": {"interval": 2, "memory": "percent"}},
    {"id": "network", "api": 1, "enabled": false, "position": "right", "options": {"interval": 2, "units": "bytes"}}
  ]
}
```

The local reader ignores unknown IDs and preserves their records when editing another module. Invalid records cannot enable a module. A malformed file leaves the shell usable and the original file intact. [Portable archives](../kuon/lib/backups.py) require known IDs, matching APIs, exact fields and valid options. They reject opaque data and entry points. The file is limited to 16 KiB and 64 entries.

For diagnostics, the existing KUON IPC status includes a `plugins` object with loaded IDs, order per side, failed IDs, sampler activity, read counts and readiness flags. It contains no interface names or packet contents.
