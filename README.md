# Drobituary

*Drobo is survived by your Drobo.*

A Mac app and a Prometheus exporter that look after a Drobo FS, now that the company is gone and Drobo Dashboard is on
its way out. Written in [Blood](https://github.com/anomalyco/blood). There are two programs:

- **Drobituary**, a Mac app. It sits in the menu bar, shows how the Drobo is, and has a window for the settings.
- **drobo_exporter**, a daemon for Linux. It answers Prometheus on `/metrics`.

Either one can send alerts to a webhook.

**This is fully vibe coded.** Your mileage may vary.

![The Status page: the front of the Drobo with its lights, and how much space is free](docs/status.png)

| Shares and users | Tools | In the menu bar |
|---|---|---|
| ![The Shares and users page](docs/shares.png) | ![The Tools page](docs/tools.png) | ![The menu, with the Drobo's health and space at the top](docs/menu.png) |

The pictures show the pretend Drobo that comes with the app.

## Only tested on a Drobo FS

The one Drobo this has been tried on is a Drobo FS. Other network models, such as the 5N, may speak a similar protocol, but
nobody has tried them with this. Models that connect by USB, FireWire or Thunderbolt won't work.

**Pull requests for other Drobos are welcome.** Start with `drobo/status.blood` and `drobo/protocol.blood`, and say which model
and firmware you tried it on. If you'd rather not write code, open an issue with what your Drobo sends when you connect:
`nc <its address> 5000`, then Ctrl-C. Take the serial number out first, because passwords are scrambled with it.

## Download

The [latest release](https://github.com/philk/drobituary/releases/latest) has:

- **The Mac app**, for Apple silicon and macOS 15 or later. It isn't notarized by Apple, so macOS blocks it the first time.
  Try to open it, then go to System Settings > Privacy & Security and choose Open Anyway.
- **drobo_exporter for Linux**, for Intel and AMD (`amd64`) or ARM (`arm64`), with its systemd unit and alerting rules.

`SHA256SUMS.txt` has the checksums.

## What has been tried on a real Drobo

Tried on a Drobo FS with firmware 1.2.7: connecting, reading every setting, the status and the monitoring.

**No change has been saved to a real Drobo yet, and none of the Tools have been used on one.** Those have only run against a
pretend Drobo written from Drobo Dashboard's code. The first time:

1. Make sure anything you can't lose has a copy elsewhere.
2. Tools > Blink lights. This proves commands work and changes nothing.
3. General > Lights: change the brightness, save, and change it back.
4. Then a small settings save, such as adding a user and removing it again. Network and drive protection come last.

If the Drobo refuses changes, disconnect and connect again with "Sign in as the administrator" on.

## The Mac app

    ./make-app.sh                                    # builds "Drobituary.app"
    open -n "Drobituary.app" --args --practice        # tries everything on a pretend Drobo

It needs an Apple silicon Mac with macOS 15 or later. Building needs Blood 0.0.21 and Clang. The first time you connect,
macOS asks whether the app may use the local network. Allow it.

The menu bar icon is a little Drobo. It gets an orange mark for a warning, a red one for something critical and a blue
one while the Drobo is working on its drives. It's faint when there's no news from the Drobo. Its menu says what's wrong. Closing the window leaves the app in the menu bar; Quit is in its menu. To start it when you
log in, move it to Applications and add it in System Settings > General > Login Items.

The app's icon is drawn by `mac/icon/icon.swift`. After changing it, run `mac/icon/make-icon.sh`.

| Page | |
|---|---|
| Status | health, space, serial number, firmware, and the front of the Drobo with its lights as they are now |
| General | protection against one or two drive failures, drive sleep, light brightness |
| Network | name, workgroup, automatic or manual address, DNS, frame size |
| Administrator | name, password, DroboApps on or off |
| Shares and users | add, rename and remove both; access for each user; Time Machine and its limit |
| Notifications | the webhook |
| Tools | blink, set the clock, diagnostics, standby, restart, shut down |

Before saving, it reads the settings again and stops if they've changed since you loaded them. It sends a change
once, never repeats it, and reads it back to check. If the Drobo ends the connection, the app opens a new one. Settings it doesn't know are sent back as they were.

**Erasing the Drobo** is at the bottom of Tools, behind a link, a red panel and typing the Drobo's name. No test
does it, and the pretend Drobo refuses it. It has never been tried.

Left out on purpose:

- **Firmware updates and disk pack repair.** A mistake in either could cost you the Drobo or its data. The last
  firmware for the FS was 1.2.7.
- **Managing single DroboApps.** The FS refuses it; Drobo Dashboard only offered it on later models. To install an app,
  copy its `.tgz` to the `DroboApps` share and restart the Drobo.
- **The Drobo's own email alerts.** The webhook replaces them. If they were on, they stay on.
- **Drive make, serial number and error count.** The FS doesn't send them.
- **Mounting shares.** Use Finder: Go > Connect to Server.

## The Linux daemon

It only listens to the Drobo's status port, sends it nothing and can't change anything. It looks every 30 seconds.

With Docker:

    docker build -t drobo-exporter .
    docker run -d --name drobo-exporter --restart unless-stopped -p 9750:9750 -e DROBO_ADDRESS=192.168.1.40 drobo-exporter

Without, use the program from a [release](https://github.com/philk/drobituary/releases/latest), or take it out of the
build like this, and run it with systemd. It's one file and needs only `curl`, for the webhook:

    docker build --target program --output out .
    sudo install out/drobo_exporter /usr/local/bin/
    sudo mkdir -p /etc/drobo_exporter
    echo DROBO_ADDRESS=192.168.1.40 | sudo tee /etc/drobo_exporter/env
    sudo install -m 600 /dev/stdin /etc/drobo_exporter/webhook    # paste the address, then Ctrl-D
    sudo install -m 644 exporter/drobo_exporter.service /etc/systemd/system/
    sudo systemctl enable --now drobo_exporter

If it will run on another kind of processor than the one you build on, add `--platform linux/amd64` or `linux/arm64`
to `docker build`. The Intel build needs a processor from about 2013 or later (x86-64-v3).

| Option | Environment | |
|---|---|---|
| `--drobo` | `DROBO_ADDRESS` | the Drobo's IP address |
| `--port` | `DROBO_PORT` | 9750 |
| `--listen` | `DROBO_LISTEN` | 0.0.0.0 |
| `--every` | `DROBO_EVERY` | seconds between looks, 30 |
| `--webhook-file` | `DROBO_WEBHOOK_FILE` or `DROBO_WEBHOOK_URL` | where alerts go |

For Prometheus:

    scrape_configs:
      - job_name: drobo
        static_configs:
          - targets: ["the-linux-box:9750"]

`exporter/alerts.yml` has alerting rules. The metrics worth knowing:

| Metric | |
|---|---|
| `drobo_up` | whether the Drobo answered last time |
| `drobo_healthy` | 1 if there's no warning or critical problem |
| `drobo_problem{problem,severity,title}` | 1 for each thing that's wrong |
| `drobo_capacity_bytes`, `drobo_used_bytes`, `drobo_free_bytes` | space |
| `drobo_rebuilding` | 1 while it's rearranging data |
| `drobo_bay_healthy{bay}`, `drobo_bay_drive_present{bay}`, `drobo_bay_capacity_bytes{bay}` | the bays |
| `drobo_webhook_sent_total`, `drobo_webhook_failures_total` | alerts |

`/healthz` says whether the daemon itself works, not the Drobo.

## The webhook

An alert goes out when a problem starts and when it's over, and when the Drobo hasn't answered three times in a row.
If sending fails, it's tried again with every look for about an hour. Slack and Discord addresses get a message in
their own form. Anything else gets JSON:

```json
{
  "event": "started",
  "problem": "a_drive_has_failed",
  "severity": "critical",
  "title": "A drive has failed",
  "detail": "Replace the drive whose light is blinking red.",
  "text": "Drobo-FS: A drive has failed. Replace the drive whose light is blinking red.",
  "drobo": {
    "name": "Drobo-FS",
    "serial": "0db123456789"
  }
}
```

`event` is `started`, `cleared` or `test`. `severity` is `critical`, `warning` or `info`.

Set it up in the app or in the daemon, not both, or every alert arrives twice. The daemon is the better place if
the Mac sleeps. To add another way of notifying, start from `post_event` in `drobo/webhook.blood`.

## Security

The Drobo's protocol isn't encrypted. Passwords are only scrambled with a key made from the serial number, so
anyone on the network could read them. Don't reuse a password you care about, and don't make the Drobo
reachable from the internet. Both programs only connect to private addresses.

The app keeps the Drobo's address and the webhook in `~/Library/Application Support/Drobituary`, readable only by
you, and never stores a password. Anyone who can reach the daemon's port can read the metrics, including the serial
number.

## The protocol

The Drobo sends its status as XML on TCP port 5000, once for each connection and again when something changes. It
takes commands on port 5001. `protocol.blood` has the frames, `status.blood` the status codes and `config.blood` the
settings documents.

Still guesses:

- whether the FS wants a sign-in before it accepts changes (reading works without)
- whether the status connection has to stay open while commands are sent (the app keeps it open)
- how often it wants a heartbeat (the app sends one every 5 seconds)
- how it reports a failed sign-in

"Find my Drobo" isn't how Drobo Dashboard does it. That listens for a broadcast whose layout I only partly worked out, so
the app tries port 5000 on each address near the Mac's. Typing the address always works.

## Work on it

    blood test
    blood check

| Folder | |
|---|---|
| `drobo/` | everything about the Drobo: protocol, settings, monitoring, webhook, the pretend Drobo |
| `mac/` | the app. `menubar.m` is the only part that isn't Blood |
| `exporter/` | the daemon |

GitHub Actions checks, tests and builds everything on each push and pull request. To publish a release, set the version in
`mac/package.blood`, commit, and push a tag that matches it:

    git tag v0.3.0 && git push origin v0.3.0

## Thanks

The Drobo-Dashboard-REBORN, OpenDroboProject and drobo-dashboard projects on GitHub documented much of the
protocol. Only facts were taken from them, no code.

## License

[Apache 2.0](LICENSE). The programs are built with Blood and its packages, which have their own licenses: see
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

Drobituary isn't made or endorsed by Drobo, Inc., StorCentric or whoever owns the Drobo name now. It's used here only to
say what this works with.
