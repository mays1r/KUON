# KUON plugin API 1

KUON 1.2.0 loads trusted QML shipped in the verified KUON payload. There is no plugin directory under the user profile, online catalog, remote import or command field. A built-in runs in the shell process with the shell's privileges. Review it as application code.

The [cat](../kuon/shell/plugins/Cat.qml) has a taskbar view. [System Monitor](../kuon/shell/plugins/SystemMonitor.qml), [Network Monitor](../kuon/shell/plugins/NetworkMonitor.qml) and [CPU temperature](../kuon/shell/plugins/Thermal.qml) have both taskbar and [Nimb](screenshots/nimb.png) views. [Settings](screenshots/sensors-120.png) reads all four manifests.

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
| `positions` | Allowed subset of `left`, `right` and `nimb`. The first position is the default, with the cat on the right for compatibility. |
| `defaultEnabled` | Boolean. Defaults to true for the original three plugins. CPU temperature opts out. |
| `parameters` | Ordered records with `key`, localized `title`, typed `default`, allowed `values` and a pair of `labels` per choice |

Keep parameter keys distinct from `enabled`, `position` and `move`. Use finite choices and stable types. Changing a saved schema requires migration or compatibility handling. A module version bump alone does not migrate data.

## Host and views

[Extensions.qml](../kuon/shell/services/Extensions.qml) owns one loader per registered ID. Activation requires a ready KUON session or disposable preview, a loaded profile, a compatible manifest and an enabled record.

- The QML root declares `api: 1`, the matching `pluginId`, and two `Component` properties named `widget` and `details`. A missing file, failed load, wrong API or mismatched ID leaves that module inactive.
- The host binds `options` and `samples`, registers the instance and emits `start()`. Options update by binding. Treat them as read-only. A module can implement `onStart` and `onStop`. Do not start work in `Component.onCompleted` because the host has not validated the instance yet.
- [PluginStrip](../kuon/shell/panel/PluginStrip.qml) creates the widget on each output. Set `normalWidth` and `compactWidth` in logical pixels and provide `description` for accessibility. Use the allocated width. On very tight panels the host uses the manifest icon. The host handles input and animates the space.
- If `positions` includes `nimb`, supply a third `Component` named `island`. [Monitors](../kuon/shell/nimb/Monitors.qml) mounts the tile while the overview is open. [MonitorPage](../kuon/shell/nimb/MonitorPage.qml) reuses `details` inside Nimb. The host handles the hit target, back action and settings link.
- [QuickPanel](../kuon/shell/panel/QuickPanel.qml) loads `details` only while open. Its root should size vertically from its content. `settingsRoute` defaults to `plugins`. The network monitor sets `network`. Escape and outside clicks use normal panel dismissal.
- Reordering or changing sides keeps the same module instance. Views may be recreated. Keep shared data and subscriptions out of views.
- When disabled or disconnected, the host dismisses the module's popup, removes its feed requests, emits `stop()` and unloads the component. Parent resources to the instance and release any external subscriptions in `onStop`. Avoid persistent processes, independent polling loops and heavy effects.

## Shared measurements

Declare `feeds: ["system"]`, `feeds: ["network"]` or `feeds: ["thermal"]`. [Sampler.qml](../kuon/shell/plugins/Sampler.qml) shares a single one-shot timer across all subscribers and outputs. It schedules each active feed at its shortest requested `interval` in seconds. The cat and the system and network monitors allow 1, 2 or 5 seconds and default to 2. An unused feed releases its FileViews. Disabling the last plugin unloads the sampler. The cat and System Monitor share the same CPU counters. Only System Monitor requests memory. A visible Home can reuse these readings. The network tile takes two initial samples before it backs off to at most one reading every 10 seconds while hidden inside Nimb. Revealing the tile refreshes it using the actual elapsed time.

CPU temperature is disabled by default. When enabled, [thermal.py](../kuon/lib/thermal.py) runs once to locate the first readable Linux `coretemp` package channel or a CPU thermal zone. The shared sampler reads millidegrees Celsius at 2, 5 or 10 second intervals. The tile pauses while folded. No timer is scheduled for an unavailable or unplugged channel. Toggle off and on to rediscover it. Fahrenheit is a view preference.

[CatMotion.js](../kuon/shell/plugins/CatMotion.js) selects sleep, walk, run and jump at rising CPU levels of 0, 12, 35 and 70%. Dropping two points below a threshold switches back. A missing first reading displays a dash. [CatSprite](../kuon/shell/plugins/CatSprite.qml) clips one cached texture and advances its frame at most once every 91 ms. Reduced motion, a hidden view or a focused fullscreen window stops the frame timer. One Wayland idle notification per cat instance pauses the animation after 30 seconds without input. There is no input device access. The sampler continues to track CPU load.

| Binding | Meaning |
| --- | --- |
| `samples?.system?.cpu?.percent` | Busy percentage between two aggregate `/proc/stat` samples, with idle and iowait excluded from busy time |
| `samples?.system?.memory` | `total`, `available` and `used` in KiB plus `percent` from `/proc/meminfo` |
| `samples?.thermal?.degrees` | CPU package temperature in Celsius or `null` when unavailable |
| `samples?.network?.counters` | Selected interface `name`, `rx` and `tx` in bytes, `down` and `up` in bytes per second |

[Samples.js](../kuon/shell/plugins/Samples.js) chooses the lowest-metric IPv4 default route, then a connected Quickshell interface, then the sole non-loopback interface. This avoids adding a VPN and its carrier together. Rates use elapsed time and `/proc/net/dev`. UI labels convert to decimal bytes or bits per second. Handle missing values, the first sample, counter resets and changes of interface with a dash.

## Portable profile

An untouched profile needs no new file. A change goes through `Extensions.set(id, field, value)`, the existing personal settings writer and an atomic replacement of `~/.config/kuon/extensions.json`. `move` takes `-1` or `1`. The ordered list determines placement in each location. Version 1.1.0 validates exactly the earlier built-ins for ZIP backups. To keep rollback compatible, `sensors.json` holds the thermal record and its insertion index. The reader joins them into the same catalog. Portable Profile ZIPs store the combined list. If the new file is absent, KUON reads the previous `plugins.json` and supplies defaults for missing built-ins. It leaves the old file untouched for rollback.

```json
{
  "format": 1,
  "items": [
    {"id": "cat", "api": 1, "enabled": true, "position": "right", "options": {"interval": 2, "caption": true}},
    {"id": "system", "api": 1, "enabled": true, "position": "nimb", "options": {"interval": 2, "memory": "percent"}},
    {"id": "network", "api": 1, "enabled": true, "position": "nimb", "options": {"interval": 2, "units": "bytes"}}
  ]
}
```

The local reader ignores unknown IDs and preserves their records when editing another module. Invalid records cannot enable a module. A malformed file leaves the shell usable and the original file intact. [Portable archives](../kuon/lib/backups.py) require known IDs, matching APIs, exact fields and valid options. They reject opaque data and entry points. The file is limited to 16 KiB and 64 entries.

For diagnostics, the existing KUON IPC status includes a `plugins` object with loaded IDs, order per location, cat activity, failed IDs, sampler activity, read counts and readiness flags. It contains no interface names or packet contents.
