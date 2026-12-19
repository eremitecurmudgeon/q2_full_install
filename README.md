# Eremite Curmudgeon

Welcome to my quiet corner of GitHub.

An *eremite* is a hermit—someone who keeps to a solitary, out-of-the-way life—and
a *curmudgeon* is a plainspoken old hand who prefers things straightforward,
well-built, and free of fuss. Put the two together and you have a fair portrait
of why I work under this handle: I value my privacy, keep a reclusive schedule,
and would rather let tidy shell scripts and working code do the talking.

## Background

I spent my working years administering Unix and Linux systems in the telecom
industry until one of the very large carriers went bankrupt. These days I have
more quiet hours than I used to, and I spend a fair share of them keeping old
hardware useful and classic software running properly.

This account started with a refurbished laptop for my great-grandchild. It was
still a very capable machine for its day, just shy of Windows 11 hardware
requirements, so Debian went on it instead. He likes games, I loved Quake II
when it was first released, and noticing Debian packaged something called
**Yamagi Quake II** led me straight to `yamagi.org` and the upstream
`yquake2` repositories on GitHub.

I whipped up a quick shell script to install the suite and share Linux,
Quake II, and a little programming with him. Over the better part of a year,
that quick helper turned into a focus and then a full-blown obsession—dusting
off classic shell habits, re-learning a bit of C, and occasionally wishing Perl
were still the hot scripting language it was 25 years ago.

After playing through and beating the games I could, the last one on my list
kept crashing hard enough to be unplayable. What began as *"I just want to play
this game that keeps crashing"* and *"I want to share Linux, Quake II, and
programming with the grand kiddo"* grew into handling every edge case I could
think of so other players could install and run the whole suite cleanly too.

## Repositories

- **[`q2_full_install`](https://github.com/eremitecurmudgeon/q2_full_install)**
  — Automated Bash installer and source-build suite for Yamagi Quake II
  (`yquake2`) on Debian-based Linux distributions (Debian, Ubuntu, Linux Mint,
  Pop!_OS, Kali Linux, MX Linux, Zorin OS, and ChromeOS Crostini). It installs
  build dependencies via `apt-get` (building SDL3 from source when needed),
  compiles the engine and mission packs, verifies downloaded game assets by
  exact byte size and MD5 checksum with resume support, preserves existing user
  configurations, installs upstream and mod documentation and licenses under
  `/usr/share/games/quake2/docs/`, and finishes with automated smoke tests.
- **[`slightmechanicaldestruction`](https://github.com/eremitecurmudgeon/slightmechanicaldestruction)**
  — Maintained community fork carrying crash fixes that make *Slight Mechanical
  Destruction* playable from start to finish.
- **[`3zb2`](https://github.com/eremitecurmudgeon/3zb2)**
  — Maintained community fork of *3rd Zigock Bot II* with cross-platform,
  case-insensitive config and asset path lookups so files under `~/.yq2/3zb2/`
  load cleanly on Linux as well as Windows.
- **[`ref_gl4`](https://github.com/eremitecurmudgeon/ref_gl4)**
  — Maintained fork carrying targeted OpenGL 4 renderer fixes while upstream
  maintainers work through their release cycle.

Upstream Yamagi repositories (`yquake2`, `xatrix`, `rogue`, and `ctf`) are
cloned directly from upstream and never mirrored or modified here. No
commercial game data or soundtrack files are hosted in any repository.

## Contact

Bug reports, distro compatibility notes, and pull requests are welcome on the
relevant repository once public. For direct correspondence:
`eremitecurmudgeon@gmail.com`.
