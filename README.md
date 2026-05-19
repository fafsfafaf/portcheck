# portcheck

> **nmap-lite without root** — pure bash TCP port scanner with banner grabbing. No installs, no sudo, no nmap, no python. Just `/dev/tcp` + `xargs -P`.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Bash](https://img.shields.io/badge/shell-bash-1f425f.svg)](#)
[![No root](https://img.shields.io/badge/root-not%20needed-brightgreen.svg)](#)
[![Stars](https://img.shields.io/github/stars/fafsfafaf/portcheck?style=social)](https://github.com/fafsfafaf/portcheck/stargazers)

```bash
curl -fsSL https://raw.githubusercontent.com/fafsfafaf/portcheck/master/portcheck.sh | bash -s -- example.com
```

## Demo

Recorded with [asciinema](https://asciinema.org/). View it locally:

```bash
# install asciinema if needed: pip install asciinema
asciinema play demo.cast
```

Or upload to asciinema.org for an embeddable badge:

```bash
asciinema auth      # one-time, opens browser
asciinema upload demo.cast
```

## Why

You want to check what's open on a host. You don't have nmap. You don't have root. You don't want to `apt install` anything. You have bash.

`portcheck` uses bash's built-in `/dev/tcp` and parallel `xargs` to scan ~100 ports per second, identifies common services, and grabs HTTP/SSH/SMTP/TLS banners.

## Usage

```bash
bash portcheck.sh example.com                 # top 100 ports (fast)
bash portcheck.sh example.com 1-1000          # range
bash portcheck.sh example.com 22,80,443,8080  # explicit list
bash portcheck.sh example.com all             # extended top-1000
```

## Output

```
portcheck v1.0.0 · scanning example.com

  PORT    SERVICE            BANNER
  ──────  ────────────────  ─────────────────────────────────────
  22      ssh               SSH-2.0-OpenSSH_9.6p1 Ubuntu
  80      http              Server: nginx/1.24.0
  443     https             CN = example.com, O = Example LLC
  6379    redis             —

  scanned 100 ports · 4 open · 3s
```

## Features

- **Zero dependencies** — only bash, no nmap/nc/python
- **No root needed** — uses `/dev/tcp`, not raw sockets
- **Fast** — `xargs -P 100` for parallel scanning (~100 ports/sec)
- **Banner grabbing** — HTTP `Server:`, SSH version, SMTP/POP/IMAP greeting, TLS cert subject
- **Service detection** — 30+ well-known ports labeled (redis, postgres, mongodb, kafka, elasticsearch, docker-api, …)
- **Single file** — copy/paste it anywhere, even in containers without package managers

## Install

```bash
sudo curl -fsSL https://raw.githubusercontent.com/fafsfafaf/portcheck/master/portcheck.sh -o /usr/local/bin/portcheck
sudo chmod +x /usr/local/bin/portcheck
portcheck example.com
```

## Caveats

- TCP-only (no UDP scan)
- ~1s timeout per port — slower than nmap on very high-latency networks
- Banner grabbing is best-effort and intentionally minimal
- **Only scan hosts you own or have permission to scan.**

## License

MIT
