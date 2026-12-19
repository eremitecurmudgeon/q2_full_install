================================================================================
                                q2_full_install
          Automated Installer for the Yamagi Quake II (yquake2) Suite
================================================================================

  Automated installer and build script for the Yamagi Quake II (yquake2)
  software suite on Debian-based Linux systems. It compiles yquake2 and its
  official and community mission packs from source, downloads game assets,
  installs default configurations and desktop launchers, and verifies the
  installation with automated smoke tests.


Contents:
    Features
    Minimum Requirements
    Quick Start
    Games Installed
    Supported Distributions
    ChromeOS Notes
    Command-Line Options
    Default Directory Locations
    Cvars & autoexec.cfg Enhancements
    Contributing, Disclaimer & License

================================================================================
  FEATURES
================================================================================

  * Automatic Dependency Installation: Automatically resolves and installs all
    required build tools, utilities, and development libraries via apt-get
    (and builds SDL3 from source if libsdl3-dev is not available in apt).

  * Source Compilation: Builds yquake2 along with 3zb2, baseq2, ctf, rogue,
    smd, xatrix, and zaero from upstream and maintained community Git
    repositories (jugfull is installed from downloaded game data and requires
    no compiled binary).

  * Maintained Community Forks & Fixes: Builds community mission packs and
    components from maintained Git forks carrying targeted fixes not yet
    merged upstream. Slight Mechanical Destruction is now fully playable with
    all known crashes resolved through patches currently available only via
    these repositories. Additional fixes are awaiting review while a very busy
    development team works through an active release cycle.

  * Pre-Flight System Checks: Validates Bash version (4.3+), Linux distribution
    compatibility, free disk space (8.0 GiB recommended minimum), external host
    reachability, system RAM (3.5 GiB total / 1.5 GiB usable), and display/DRI
    graphics capabilities.

  * Automated Smoke Tests: Verifies SDL3 linkage, shared library resolution,
    binary PATH symlink, file/directory permissions, desktop entry validation,
    SVG icons, renderer startup (ref_gl4, ref_vk), and mod launches
    (automatically skipping GUI renderer checks in headless sessions).

  * Non-Clobbering Configuration: Installs default config.cfg and autoexec.cfg
    files into /home/<username>/.yq2/baseq2/ on fresh installs, and leaves
    existing tuned Yamagi configurations untouched. Enables new Yamagi game
    enhancements in existing legacy configs without changing user settings,
    after making backups.

  * Keyboard and Mouse Pre-Configured: Controls are pre-mapped out of the box,
    with upstream documentation and a custom keyboard map provided in the
    desktop Applications menu alongside game launchers.

  * Complete Yamagi & Mod Documentation: Collects and installs available
    documentation and license files from the Yamagi repositories, mod
    distributions, and this installer, into /usr/share/games/quake2/docs/
    during installation.

  * Optional Plain-Text Logging: Logging is disabled by default and can be
    enabled with --write-log (default filename: ./log-install.log, prefixed with
    log- to prevent accidental deletion during install* tab completion).

================================================================================
  MINIMUM REQUIREMENTS
================================================================================

  * Supported Linux Operating System: Requires a Linux kernel. Debian and many
    of the most popular Debian-derivative distributions are supported out of
    the box (see Supported Distributions below).
    - Unlisted Debian derivatives can be tested using --any-debian-distro.
    - Non-Debian Linux distributions can be attempted by advanced users using
      --any-linux-distro after reading the full documentation and Developer
      Options below.

  * Free Disk Space (8.0 GiB Total Recommended Minimum):
    - Game Data, Source Builds & Downloads:     ~6.5 GiB (worst-case peak with
                                               --save-all enabled)
    - System Dependencies (apt-get overhead):  ~1.1 GiB (worst-case on a fresh
                                               minimal Debian 13 install;
                                               ~0.85-1.05 GiB on Debian 12 /
                                               Ubuntu 24.04; less if desktop
                                               dev tools are already installed)
    - Combined Total Free Space Required:      ~7.6 GiB (8.0 GiB recommended
                                               for safe headroom)

  * Regular User Account with sudo: Run ./install.sh as a standard non-root
    user. The script authenticates sudo once at startup and refreshes
    credentials automatically during system-level package installation.

    NOTE FOR MINIMAL DEBIAN INSTALLATIONS: If you installed Debian using a
    netinst ISO and set a root password during setup, sudo may not be installed
    by default. Install sudo and add your user to the sudo group before running
    install.sh:

    su -c "apt-get update && apt-get install -y sudo && usermod -aG sudo $USER"
    (Log out and back in after adding your user to the sudo group.)

  * Internet Access: Required to install system packages via apt-get, clone
    source repositories from github.com, and download verified release archives
    from deponie.yamagi.org and archive.org.

================================================================================
  QUICK START
================================================================================

  Option A -- Download ZIP (no git required):

    1. On GitHub, click Code -> Download ZIP to save q2_full_install-main.zip.

    2. Extract the archive and enter the directory:
         unzip q2_full_install-main.zip
         cd q2_full_install-main

    3. Run the installer as a regular user (do NOT run with sudo):
         ./install.sh

  Option B -- Clone with git:

    1. Clone the repository and enter the directory:
         git clone https://github.com/eremitecurmudgeon/q2_full_install.git
         cd q2_full_install

    2. Run the installer as a regular user (do NOT run with sudo):
         ./install.sh

  Optional -- enable plain-text logging (writes ./log-install.log):
    ./install.sh --write-log

================================================================================
  GAMES INSTALLED
================================================================================

  Game Title                         User Configuration Directory
  ---------------------------------  -----------------------------------------
  Quake II                           ~/.yq2/baseq2
  Three Wave Capture The Flag        ~/.yq2/ctf
  Juggernaut: The New Story          ~/.yq2/jugfull
  Ground Zero                        ~/.yq2/rogue
  Slight Mechanical Destruction      ~/.yq2/smd
  The Reckoning                      ~/.yq2/xatrix
  Zaero - Stroggos Mining Colony     ~/.yq2/zaero

  Bots for Experts:
  3rd Zigock Bot II *                ~/.yq2/3zb2

  * See the 3rd Zigock Bot II User Guide in the desktop Applications menu.

================================================================================
  SUPPORTED DISTRIBUTIONS
================================================================================

  The installer explicitly validates the following Linux distributions:

  Distribution          Supported Versions     Notes
  --------------------  ---------------------  -------------------------------
  Debian                12, 13 or newer        Native support
  Ubuntu                22.04, 24.04, 26.04    Native support
                        or newer
  Linux Mint            21.x, 22.x, 27         Ubuntu-based
                        or newer
  Pop!_OS               22.04 or newer         Ubuntu-based
  Kali Linux            Rolling / current      Debian-based
  MX Linux              23, 25 or newer        Debian-based
  Zorin OS              17, 18 or newer        Ubuntu-based
  ChromeOS (Crostini)   Debian 12+ container   Auto-detected via Crostini
                                               markers (/dev/.cros_milestone
                                               or cros.list)

  UNLISTED DEBIAN DERIVATIVES:
  By default, non-Linux operating systems are rejected unconditionally and
  unlisted Debian variants are blocked. To attempt an install on an unlisted
  Debian derivative, see Developer Options below.

  OTHER LINUX DISTROS:
  Non-Debian Linux distributions are rejected by default. If you have
  installed Debian package management tools on a non-Debian Linux system and
  wish to test an installation, see Developer Options below, read all the
  documentation, and have a look at the shell script code. Good luck and let
  us know how it goes!

  COMPILER WARNINGS ON NEWER RELEASES:
  Newer releases such as Ubuntu 26.04 and Linux Mint 27 ship stricter C
  compilers that may print non-fatal warnings while building older mission
  pack source code. As long as the installer completes and passes its smoke
  tests, the warnings are harmless and the games will play normally.

================================================================================
  CHROMEOS NOTES
================================================================================

  If you are installing on a Chromebook using the ChromeOS Linux development
  environment (Crostini):

  1. Resize the Linux Disk
     ChromeOS allocates ~10 GB by default. Increase the Linux disk size to at
     least 15-20 GB in Settings -> Developers -> Linux development environment
     before running ./install.sh.

  2. Graphics Renderer
     Crostini's VirtIO-GPU (virgl) supports OpenGL well (vid_renderer "gl4" or
     "gl3"). Vulkan (ref_vk) availability depends on whether your Chromebook
     hardware supports venus Vulkan passthrough.

  3. Mouse Pointer Lock (360-Degree Turning)
     In first-person shooters, moving the mouse turns your view continuously
     while the cursor stays locked in the center of the window. In ChromeOS,
     Crostini Linux windows may allow the cursor to hit the screen edge,
     stopping your view from turning further. To fix this, open the Chrome
     address bar, navigate to chrome://flags/#exo-pointer-lock, set the flag to
     Enabled, and restart Chrome.

================================================================================
  COMMAND-LINE OPTIONS
================================================================================

  Standard Options (shown in ./install.sh --help):

    -h, --help               Show help message (also: help, -help, h, ?, -?)
    -q, --silent             Errors and critical summaries only (level 0)
        --normal             Standard progress and summaries (level 1, default)
    -v, --verbose            Detailed file operations and step output (level 2)
        --debug              Full verbose output plus execution trace (level 3)
        --write-log [path]   Write plain-text log (default: ./log-install.log)
                             Accepts space, =, or attached path; directories
                             append log-install.log automatically.
                             (Alias: --log [path], --log=<path>)
        --save-downloads     Keep downloaded archives in assets/downloads
        --uninstall          Remove installed binaries, libraries, game data,
                             desktop entries, icons, source-built SDL3 files,
                             and staging directories (leaves apt packages and
                             ~/.yq2 user configs/saves intact; also: -uninstall)

  Developer & Testing Options (omitted from --help; see script header):

        --no-smoke-test        Skip post-install binary, renderer, & mod tests
        --save-builds          Keep temporary build directory (assets/builds)
        --save-game-data       Keep extracted game data (assets/game_data)
        --save-desktop-entries Keep temporary .desktop staging
        --save-all             Keep all temporary directories and downloads
        --any-debian-distro    Allow any Debian- or Ubuntu-derived distro
                               (detected via ID_LIKE or /etc/debian_version),
                               such as elementary OS or TUXEDO OS
        --any-linux-distro     Allow any Linux distribution regardless of family
                               (for advanced users on non-Debian systems;
                               non-Linux kernels are still rejected)
        --skip-checks          Skip pre-flight OS, disk, internet, & RAM checks

================================================================================
  DEFAULT DIRECTORY LOCATIONS
================================================================================

  Component                        Default Path
  -------------------------------  -------------------------------------------
  User Configs and Saves           /home/<username>/.yq2 (or ~/.yq2)
  Game Data                        /usr/share/games/quake2
  Game Executable Libraries        /usr/lib/yamagi-quake2
  Game Icons                       /usr/share/icons/hicolor/scalable/apps/
  Game Desktop Entries             /usr/share/applications
  PATH-Accessible Symlink          /usr/local/bin/quake2

================================================================================
  CVARS & AUTOEXEC.CFG ENHANCEMENTS
================================================================================

  Full documentation for all Yamagi Quake II console variables (cvars) is
  installed locally and accessible directly from the desktop Applications menu
  (under "All Quake II Documents").

  On fresh installs, the installer writes a pre-tuned autoexec.cfg to
  ~/.yq2/baseq2/autoexec.cfg (paired with config.cfg defaulting to OpenGL 4
  at automatic native desktop resolution). If an existing non-Yamagi
  autoexec.cfg is detected, the installer backs it up and appends core
  Yamagi and Vulkan enhancements without altering user bindings or settings:

  Gameplay & Bugfixes:
    aimfix "1"                     Fix vanilla crosshair bullet drift
    g_monsterfootsteps "1"         Enable monster footstep sounds
    g_commanderbody_nogod "0"      Keep Tank Commander body indestructible
    g_fix_triggered "1"            Fix broken triggered spawns in expansions
    g_disruptor "1"                Ground Zero: enable cut Disruptor weapon

  Engine Timing & Client Behavior:
    busywait "1"                   Tight timing loop for smooth frame pacing
    cl_async "1"                   Decouple render FPS from packet FPS
    cl_maxfps "-1"                 Auto-select optimal packet rate (45-90 Hz)
    cl_loadpaused "1"              Pause during single-player savegame load
    sv_optimize_sp_loadtime "31"   Enable all single-player map load speedups
    sv_optimize_mp_loadtime "31"   Enable all multiplayer map load speedups

  Visual, OpenGL 4 & Vulkan Fine-Tuning:
    cl_laseralpha "0.5"            Slightly more visible laser beams (def: 0.3)
    r_farsee "1"                   Increase max draw distance (4096 -> 8192)
    r_fixsurfsky "1"               Fix interior sky-surface lighting leaks
    gl_polyblend "1"               Screen flash on damage / item pickup (GL)
    gl_zfix "1"                    Mitigate z-fighting on overlapping brushes
    gl4_colorlight "1"             Colored lighting (0 = greyscale software)
    gl4_intensity "1.5"            3D world lighting intensity
    gl4_intensity_2D "1.5"         2D HUD/menu/console intensity
    gl4_particle_square "0"        Round GL particles (1 = square software)
    gl4_usefbo "1"                 Use FBO for underwater screen warp effect
    r_polyblend "1"                Screen flash on damage / item pickup (Vulkan)
    vk_device "-1"                 Prefer first discrete GPU (-1 = auto)
    vk_postprocess "1"             Enable Vulkan color/gamma post-processing
    vk_sampleshading "1"           Enable MSAA sample shading in Vulkan
    vk_texturemode "VK_MIPMAP_LINEAR" Trilinear texture filtering (matches GL4)
    vk_underwater "1"              Underwater screen warp effect (matches GL4)

  Advanced Audio & Music:
    al_driver "libopenal.so.1"     OpenAL shared library
    s_sdldriver "auto"             Automatic SDL audio backend selection
    s_bsp_soundpos "2"             Play door/lift sounds from closest edge
    s_occlusion_strength "0.5"     Muffle sounds behind walls/doors (OpenAL)
    s_reverb_preset "-2"           Automatic environmental reverb (OpenAL)
    s_muteonfocusloss "1"          Mute audio when game window loses focus
    cl_audiopaused "1"             Pause sound effects when game is paused
    ogg_ignoretrack0 "1"           Keep music playing after mission objectives
    ogg_pausewithgame "1"          Pause OGG soundtrack when game is paused

  External References & Guides:
    * Yamagi Quake II Cvar List (upstream documentation):
      https://github.com/yquake2/yquake2/blob/master/doc/040_cvarlist.md
    * Vanilla Quake II v3.20 Console Commands & Cvars (JakFrost reference):
      https://www.eecis.udel.edu/~portnoi/quake/quakeiicom.html
    * Quake II Gameplay, Enemies & Items Guide (Quake Wiki):
      https://quake.fandom.com/wiki/Quake_II

================================================================================
  CONTRIBUTING, DISCLAIMER & LICENSE
================================================================================

  Contributing:
    Bug reports, distro compatibility feedback, improvements, and pull requests
    are welcome at https://github.com/eremitecurmudgeon/q2_full_install.
    Please keep existing authorship notices intact when modifying or
    redistributing this script.

  Third-Party Content & Credits:
    This repository provides installation automation only and does not host,
    bundle, or claim ownership of any commercial game assets or upstream engine
    code. Game data and soundtrack files are fetched directly by the user from
    external mirrors during execution. All rights to Quake II, its official
    mission packs, community expansions, soundtrack, and engine ports remain
    with their respective creators and rights holders (id Software, Rogue
    Entertainment, Xatrix Entertainment, Team Evolve, Sonic Mayhem, and the
    Yamagi Quake II project).

    In the spirit of Free Software and Open Source, all available upstream
    documentation, readme files, and third-party licenses from the Yamagi
    Quake II repositories, community mods, asset packs, and this installer are
    preserved and installed locally under /usr/share/games/quake2/docs/, which
    can be opened directly from the "All Quake II Documents" entry in your
    desktop Applications menu.

  Author & License:
    Copyright (c) 2026 Eremite Curmudgeon
    https://github.com/eremitecurmudgeon
    Licensed under the MIT License (see the LICENSE file for full terms).
