# Vitals

Live system vitals in your Mac’s menu bar.

![macOS 14+](https://img.shields.io/badge/macOS-14%2B-222222?logo=apple)
![Swift 5.9+](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-147EFB)

Vitals shows CPU usage beside a waveform icon. Click it to see memory, swap, disk activity, network traffic, and available storage. It runs without a Dock icon or administrator privileges, and all monitoring stays on your Mac.

## Build and run

You’ll need macOS 14 or later and Xcode 15 or later (or matching Command Line Tools).

```sh
git clone https://github.com/oojBuffalo/vitals.git
cd vitals
./script/build_and_run.sh
```

The script builds and signs the local app, then opens it. Use `./script/build_and_run.sh --build` to create `dist/Vitals.app` without launching it.

## Use Vitals

Click the **waveform** in the menu bar to open the dashboard. CPU and memory appear at the top. Network and disk graphs show separate traces for each direction, and storage bars highlight volumes that are nearing capacity.

The **…** menu lets you pause monitoring, toggle the menu bar CPU percentage, open Activity Monitor, or quit Vitals. To start it at login, copy `dist/Vitals.app` to Applications and add it under **System Settings → General → Login Items**.

### What the readings mean

| Metric | What Vitals shows |
| --- | --- |
| CPU | Busy time across all logical cores, normalized to 0–100%. |
| Memory | App, wired, and compressed memory. Reclaimable file cache is excluded. |
| Swap | Swap currently in use. Hover over the swap row to see the allocated amount. |
| Network | Incoming and outgoing traffic on active Wi-Fi and Ethernet interfaces. VPN tunnels, bridges, and loopback are excluded to avoid double counting. |
| Disk I/O | Combined read and write rates from supported physical drives. |
| Storage | Free space and capacity for visible local volumes, including external drives. APFS volumes can share the same capacity. |

Live readings refresh about every two seconds, storage refreshes every 30 seconds, and graphs keep two minutes of history. Rates appear after two samples. A dash means the reading is unavailable.

## Contributing

The SwiftUI views, system sampler, and sampling state live in [Sources/Vitals](Sources/Vitals). Tests live in [Tests/VitalsTests](Tests/VitalsTests). To verify a change on macOS, run:

```sh
swift test --disable-sandbox
./script/build_and_run.sh --verify
```

To render the dashboard with sample data in light and dark mode, run `RENDER_OUT=/tmp/vitals-preview swift test --disable-sandbox --filter RenderDashboard`.

## License

No license is specified in this repository.
