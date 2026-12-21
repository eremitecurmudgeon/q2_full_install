#!/bin/bash
set -Eeuo pipefail
trap 'echo "ERROR: Command \"${BASH_COMMAND}\" failed on line ${LINENO} (exit code $?)." >&2' ERR
# * * * * *  lines above this line must stay exactly where they are  * * * * * #
################################################################################
#
#                      QUAKE II YAMAGI SUITE INSTALLER
#
#  SPDX-License-Identifier: MIT
#  Copyright (c) 2026 Eremite Curmudgeon (https://github.com/eremitecurmudgeon)
#
################################################################################

#  COMPLETE USAGE & DEVELOPER REFERENCE (INTERNAL)
#
#  USAGE:
#    ./install.sh [OPTIONS]
#
#  Run as a regular user (do not use sudo; the script elevates privileges as
#  needed). Defaults with no options work for most standard installations.
#
#  END-USER OPTIONS (Shown in --help):
#    -h, --help                   Show help message (also: help, -help, h, ?, -?)
#    -q, --silent                 Errors and critical summaries only (level 0)
#        --normal                 Standard progress and summaries (level 1, default)
#    -v, --verbose                Detailed file operations and step output (level 2)
#        --debug                  Full verbose output plus bash set -x trace (level 3)
#        --write-log [path]       Write plain-text log (default: ./log-install.log)
#                                 Accepts space, =, or attached path; directories
#                                 append log-install.log automatically.
#                                 (Alias: --log [path], --log=<path>)
#        --save-downloads         Keep downloaded archives in assets/downloads
#        --uninstall              Remove installed binaries, libraries, game data,
#                                 desktop entries, icons, source-built SDL3 files,
#                                 and staging directories (leaves apt packages and
#                                 ~/.yq2 user configs/saves intact; also: -uninstall)
#
#  DEVELOPER & TESTING OPTIONS (Omitted from --help):
#        --no-smoke-test          Skip post-install binary, renderer, and mod tests
#        --save-builds            Keep temporary build directory (assets/builds)
#        --save-game-data         Keep extracted game data staging (assets/game_data)
#        --save-desktop-entries   Keep temporary .desktop staging (assets/desktop_entries)
#        --save-all               Keep all temporary directories and downloads
#        --sabotage               Corrupt Zaero & Vulkan libs before smoke test to
#                                 verify failure detection (requires active display;
#                                 combined with --no-smoke-test triggers easter egg)
#        --any-debian-distro      Allow any Debian- or Ubuntu-derived distribution
#                                 (detected via ID_LIKE or /etc/debian_version)
#        --any-linux-distro       Allow any Linux distribution regardless of family
#                                 (for advanced users on non-Debian systems)
#        --skip-checks            Skip pre-flight OS, disk, internet, and RAM checks
#
################################################################################



################################################################################
#  IT HAS TO BE BASH >= 4.3 OR WE BAIL


if [ -z "${BASH_VERSION:-}" ]; then
        echo "ERROR: This script requires Bash. Run it with: bash $0" >&2
        exit 1
fi

if [ "${BASH_VERSINFO[0]}" -lt 4 ] || { [ "${BASH_VERSINFO[0]}" -eq 4 ] && [ "${BASH_VERSINFO[1]}" -lt 3 ]; }; then
        echo "ERROR: Bash 4.3 or newer is required (detected Bash ${BASH_VERSION})." >&2
        exit 1
fi


################################################################################
#  SET DEFAULT VALUES


working_dir=$PWD
script_name="${0##*/}"
default_log_name="log-${script_name%.sh}.log"

verbosity=1
v_opt=()
rm_v_opt=()
chmod_v_opt=()
unzip_opt=(-q)
git_opt=()
apt_opt=()

log_file="$working_dir/$default_log_name"

enable_logging=0

user_home="$HOME"
user_yq2="$user_home/.yq2"

assets=$working_dir/assets

builds=$assets/builds
desktop_staging=$assets/desktop_entries
downloads=$assets/downloads
game_data=$assets/game_data
icon_sources=$assets/icons
game_configs=$assets/configs
user_mod_cfgs=$assets/user_mod_cfgs
uninstall_mode=0

delete_builds=1
delete_desktop_entries=1
delete_downloads=1
delete_game_data=1
delete_user_mod_cfgs=1

dir_local=/usr/local
bin_symlink=$dir_local/bin/quake2
dir_game_lib=/usr/lib/yamagi-quake2
dir_game_share=/usr/share/games/quake2

system_icon_theme=/usr/share/icons/hicolor
system_icons=$system_icon_theme/scalable/apps
system_desktop_entries=/usr/share/applications

run_system_checks=1
allow_any_debian=0
allow_any_linux=0
run_smoketest=1
explicit_no_smoketest=0
sabotage=0
build_sdl3_from_source=1


################################################################################
#  COMMAND LINE OPTION PARSING


print_usage() {
        cat <<-_usage_msg_

	  USAGE:
	    ./$script_name [OPTIONS]

	  Run as a regular user (do not use sudo; the script elevates privileges as needed).
	  Defaults with no options should work for most cases.

	  OPTIONS:
	    -h, --help                 Show this help message (also: help, -help, h, ?)
	    -q, --silent               Errors and critical summaries only (level 0)
	        --normal               Standard progress and summaries (level 1, default)
	    -v, --verbose              Detailed file operations and step output (level 2)
	        --debug                Full verbose output plus execution trace (level 3)
	        --write-log [path]     Write plain-text log (default: ./$default_log_name)
	                               Accepts space, =, or attached path; directories use
	                               $default_log_name automatically
	        --save-downloads       Keep downloaded archives in assets/downloads
	        --uninstall            Remove installed binaries, libraries, game data,
	                               desktop entries, icons, and staging directories
	                               (leaves apt packages and ~/.yq2 intact)

	_usage_msg_
}


resolve_log_target() {
        local raw_target="${1:-}"

        enable_logging=1

        if [[ -z "$raw_target" ]] ; then
                log_file="$working_dir/$default_log_name"
        elif [[ "$raw_target" == */ || -d "$raw_target" ]] ; then
                log_file="${raw_target%/}/$default_log_name"
        else
                log_file="$raw_target"
        fi
}


parse_args() {
        local val

        while (( $# > 0 )); do
                case "$1" in
                        help|-help|--help|h|-h|\?|-\?)
                                print_usage
                                exit 0
                                ;;
                        -q|--silent)
                                verbosity=0
                                shift
                                ;;
                        --normal)
                                verbosity=1
                                shift
                                ;;
                        -v|--verbose)
                                verbosity=2
                                shift
                                ;;
                        --debug)
                                verbosity=3
                                shift
                                ;;
                        --write-log=*)
                                val="${1#--write-log=}"
                                resolve_log_target "$val"
                                shift
                                ;;
                        --log=*)
                                val="${1#--log=}"
                                resolve_log_target "$val"
                                shift
                                ;;
                        --write-log|--log)
                                if (( $# > 1 )) && [[ "$2" != -* && "$2" != "help" && "$2" != "h" && "$2" != "?" ]] ; then
                                        resolve_log_target "$2"
                                        shift 2
                                else
                                        resolve_log_target ""
                                        shift
                                fi
                                ;;
                        --write-log?*)
                                val="${1#--write-log}"
                                resolve_log_target "$val"
                                shift
                                ;;
                        --no-smoke-test)
                                run_smoketest=0
                                explicit_no_smoketest=1
                                shift
                                ;;
                        --sabotage)
                                sabotage=1
                                if (( explicit_no_smoketest == 0 )) ; then
                                        run_smoketest=1
                                fi
                                shift
                                ;;
                        --skip-checks)
                                run_system_checks=0
                                shift
                                ;;
                        --save-builds)
                                delete_builds=0
                                shift
                                ;;
                        --save-downloads)
                                delete_downloads=0
                                shift
                                ;;
                        --save-game-data)
                                delete_game_data=0
                                shift
                                ;;
                        --save-desktop-entries)
                                delete_desktop_entries=0
                                shift
                                ;;
                        --save-all)
                                delete_builds=0
                                delete_downloads=0
                                delete_game_data=0
                                delete_desktop_entries=0
                                delete_user_mod_cfgs=0
                                shift
                                ;;
                        --any-debian-distro)
                                allow_any_debian=1
                                shift
                                ;;
                        --any-linux-distro)
                                allow_any_linux=1
                                shift
                                ;;
                        -uninstall|--uninstall)
                                uninstall_mode=1
                                shift
                                ;;
                        --)
                                shift
                                break
                                ;;
                        *)
                                echo -e "\n ERROR: Unknown option '$1'.\n" >&2
                                print_usage >&2
                                exit 1
                                ;;
                esac
        done

        if (( $# > 0 )); then
                echo -e "\n ERROR: Unexpected positional argument(s): $*\n" >&2
                print_usage >&2
                exit 1
        fi
}


parse_args "$@"



print_sabotage() {
        cat <<-'_sabotage_lyrics_'





	  I can't stand it, I know you planned it

	  I'm gonna set it straight, this Watergate

	  I can't stand rocking when I'm in here

	  'Cause your crystal ball ain't so crystal clear

	  So while you sit back and wonder why

	  I got this fucking thorn in my side

	  Oh my God, it's a mirage

	  I'm tellin' y'all, it's a sabotage!






	_sabotage_lyrics_
}


sabotage_easter_egg() {

          print_sabotage

          if [[ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]] && command -v xdg-open >/dev/null 2>&1 ; then
                  nohup xdg-open "https://youtube.com/watch?v=z5rRZdiu1UE&autoplay=1" >/dev/null 2>&1 &
                  disown
          fi

          exit 0
}

if (( sabotage == 1 && explicit_no_smoketest == 1 )) ; then
        sabotage_easter_egg
fi



################################################################################
#  FUNCTIONS TO REPLACE ECHO AND CONTROL VERBOSITY


# PRINT MESSAGE ONLY WHEN CURRENT VERBOSITY >= REQUIRED LEVEL (DEFAULT: 1)
log_msg() {
        local req_level=1
        if [[ "${1:-}" =~ ^[0-3]$ ]] ; then
                req_level="$1"
                shift
        fi

        if (( verbosity >= req_level )) ; then
                echo -e "$*"
        fi
}

cd_and_log() {
        local target="$1"
        [[ "$PWD" == "$target" ]] && return 0
        cd "$target" || return 1
        log_msg 1 "\n Current Directory:\n $PWD\n"
}

run_quietly_if_silent() {
        if (( verbosity == 0 )) ; then
                "$@" >/dev/null
        else
                "$@"
        fi
}



################################################################################
#  PRINT OPENING BANNER

print_banner() {
        # AVOID PRINTING TWICE WHEN RE-EXECING UNDER systemd-inhibit
        if [[ -n "${INHIBITED_BY_INSTALLER:-}" ]] ; then
                return 0
        fi

        local c_reset="" c_forest="" c_bold_red="" c_bold_amber="" c_amber="" c_dim=""
        local c_m1="" c_m2="" c_m3="" c_m4="" c_m5="" c_m6="" c_m7="" c_m8=""

        if [[ -t 1 ]] ; then
                c_reset='\033[0m'
                c_forest='\033[38;5;28m'
                c_bold_red='\033[1;38;5;167m'
                c_bold_amber='\033[1;38;5;214m'
                c_amber='\033[0;33m'
                c_dim='\033[2;37m'

                # Muted spectrum palette for the 8 game/mod components
                c_m1='\033[38;5;173m'   # muted terracotta
                c_m2='\033[38;5;179m'   # warm sand
                c_m3='\033[38;5;143m'   # soft olive
                c_m4='\033[38;5;108m'   # sage green
                c_m5='\033[38;5;73m'    # dusty teal
                c_m6='\033[38;5;110m'   # slate blue
                c_m7='\033[38;5;140m'   # soft lavender
                c_m8='\033[38;5;175m'   # muted rose
        fi

        log_msg 1 "\n\n\n"
        log_msg 1 " ${c_forest}================================================================================${c_reset}\n"
        log_msg 1 "                             ${c_bold_red}FULL QUAKE II INSTALLER${c_reset}\n"
        log_msg 1 "                                       for\n"
        log_msg 1 "                          ${c_bold_amber}YAMAGI YQUAKE2 SOFTWARE SUITE${c_reset}\n"
        log_msg 1 "                                       with\n"
        log_msg 1 "   ${c_m1}3zb2${c_reset}  ${c_amber}*${c_reset}  ${c_m2}baseq2${c_reset}  ${c_amber}*${c_reset}  ${c_m3}ctf${c_reset}  ${c_amber}*${c_reset}  ${c_m4}jugfull${c_reset}  ${c_amber}*${c_reset}  ${c_m5}rogue${c_reset}  ${c_amber}*${c_reset}  ${c_m6}smd${c_reset}  ${c_amber}*${c_reset}  ${c_m7}xatrix${c_reset}  ${c_amber}*${c_reset}  ${c_m8}zaero${c_reset}\n"
        log_msg 1 "                             ${c_dim}\"audentes Fortuna iuvat\"${c_reset}\n"
        log_msg 1 " ${c_forest}================================================================================${c_reset}"
        log_msg 1 "\n\n\n"
}

print_banner


################################################################################
#  CHECK RUNNING AS A REGULAR USER AND CACHE SUDO CREDENTIALS


if [[ $EUID -eq 0 ]]; then
        echo -e "\n ERROR: Do not run this script as root or with sudo." >&2
        echo -e " Run it directly as a regular user:\n" >&2
        echo -e "     $0\n" >&2
        exit 1
fi

if [[ -z "${INHIBITED_BY_INSTALLER:-}" ]] ; then
        log_msg 1 "\n REGULAR USER: $USER"
        log_msg 1 " Authenticating sudo for system-level installation steps...\n"
fi

# INHIBIT SCREEN SAVER
if [[ -z "${INHIBITED_BY_INSTALLER:-}" ]] && command -v systemd-inhibit >/dev/null 2>&1 && [[ -d /run/systemd/system ]] ; then
        export INHIBITED_BY_INSTALLER=1
        exec systemd-inhibit \
                --what=idle:sleep:handle-lid-switch \
                --who="Yamagi Quake II Installer" \
                --why="Compiling SDL3 and Yamagi Quake II from source" \
                --mode=block \
                "$0" "$@"
fi

# KEEPALIVE - ENSURE sudo DOES NOT TIME OUT AND REQUIRE REAUTHENTICATION
sudo -v

(
        while true; do
                sudo -n true || true
                sleep 30
        done
) 2>/dev/null &
sudo_keepalive_pid=$!

cleanup_sudo() {
        if [[ -n "${sudo_keepalive_pid:-}" ]]; then
                pkill -P "$sudo_keepalive_pid" 2>/dev/null || true
                kill "$sudo_keepalive_pid" 2>/dev/null || true
                wait "$sudo_keepalive_pid" 2>/dev/null || true
                sudo_keepalive_pid=""
        fi

        # REMOVE TEMPORARY SMOKE-TEST CONFIG DIRECTORY IF PRESENT
        if [[ -n "${user_home:-}" && -d "$user_home/.yq2_smoketest" ]] ; then
                rm -rf "${user_home:?}/.yq2_smoketest" 2>/dev/null || true
        fi

        # RESTORE X11 SCREEN SAVER AND DPMS IF DISABLED
        if [[ -n "${DISPLAY:-}" ]] && command -v xset >/dev/null 2>&1 ; then
                xset s on +dpms >/dev/null 2>&1 || true
        fi
}

trap cleanup_sudo EXIT

# DISABLE X11 SCREEN SAVER / DPMS BLANKING FOR UNATTENDED SMOKE TESTS
if [[ -n "${DISPLAY:-}" ]] && command -v xset >/dev/null 2>&1 ; then
        xset s off -dpms >/dev/null 2>&1 || true
fi



################################################################################
#  INITIALIZE GLOBAL CONFIGURATION AND SHARED STATE

declare -a config_install_notes=()

declare -A desktop_dirs2names=(
        [3zb2]="3rd Zigock Bot II"
        [3zb2-html]="3rd Zigock Users Guide"
        [baseq2]="Quake II"
        [ctf]="Three Wave Capture The Flag"
        [jugfull]="Juggernaut: The New Story"
        [rogue]="Ground Zero"
        [smd]="Slight Mechanical Destruction"
        [xatrix]="The Reckoning"
        [zaero]="Zaero - Stroggos Mining Colony"
)

declare -A system_capabilities=(
        [has_bash_version]=0
        [has_supported_os]=0
        [has_disk_space]=0
        [has_internet_access]=0
        [has_enough_ram]=0
        [has_display]=0
        [has_graphics]=0
)

declare -A system_check_output=(
        [has_bash_version]=""
        [has_supported_os]=""
        [has_disk_space]=""
        [has_internet_access]=""
        [has_enough_ram]=""
        [has_display]=""
        [has_graphics]=""
)

mirror_only_outage=0

smoketest_failures=0
smoketest_skipped=0

declare -A smoketest_status=(
        [sdl3_linkage]=""
        [missing_libs]=""
        [quake2_symlink]=""
        [share_file_perms]=""
        [share_dir_perms]=""
        [share_cfg_layout]=""
        [user_cfg_layout]=""
        [desktop_validate]=""
        [system_icons]=""
        [renderer_gl4]=""
        [renderer_vk]=""
        [mod_3zb2]=""
        [mod_ctf]=""
        [mod_jugfull]=""
        [mod_rogue]=""
        [mod_smd]=""
        [mod_xatrix]=""
        [mod_zaero]=""
)

declare -A smoketest_output=(
        [sdl3_linkage]=""
        [missing_libs]=""
        [quake2_symlink]=""
        [share_file_perms]=""
        [share_dir_perms]=""
        [share_cfg_layout]=""
        [user_cfg_layout]=""
        [desktop_validate]=""
        [system_icons]=""
        [renderer_gl4]=""
        [renderer_vk]=""
        [mod_3zb2]=""
        [mod_ctf]=""
        [mod_jugfull]=""
        [mod_rogue]=""
        [mod_smd]=""
        [mod_xatrix]=""
        [mod_zaero]=""
)


################################################################################
#  PRE-FLIGHT SYSTEM CHECK FUNCTIONS

declare -a asset_download_order=(
        "textures.zip"
        "Quake 2.zip"
        "footsteps.pkz"
        "models.zip"
)

declare -A asset_files2urls=(
        ["textures.zip"]="https://deponie.yamagi.org/quake2/assets/texturepack/textures.zip"
        ["Quake 2.zip"]="https://archive.org/download/quake-2-complete/Quake%202.zip"
        ["footsteps.pkz"]="https://deponie.yamagi.org/quake2/assets/footsteps.pkz"
        ["models.zip"]="https://deponie.yamagi.org/quake2/assets/texturepack/models.zip"
)


declare -A download_sizes=(
    ["footsteps.pkz"]=927904
    ["models.zip"]=35712582
    ["Quake 2.zip"]=897697828
    ["textures.zip"]=392616668
)

declare -A asset_files2md5=(
        ["footsteps.pkz"]="5f845a2939d1190f4d9e78255cd39c58"
        ["models.zip"]="bc36b974148b973f443e8a08a17da41f"
        ["Quake 2.zip"]="642dd78daa36e20d4ec17f62c951c255"
        ["textures.zip"]="a3912c08e8911fac88738f3e78df7322"
)

verify_asset_md5() {
        local filename="$1"
        local filepath="$downloads/$filename"
        local expected_md5="${asset_files2md5[$filename]}"
        local actual_md5

        [[ -f "$filepath" ]] || return 1

        actual_md5=$(md5sum "$filepath" | awk '{print $1}')
        [[ "$actual_md5" == "$expected_md5" ]]
}

check_bash_version() {
        if (( BASH_VERSINFO[0] > 4 || (BASH_VERSINFO[0] == 4 && BASH_VERSINFO[1] >= 3) )) ; then
                system_capabilities[has_bash_version]=1
                system_check_output[has_bash_version]="GNU Bash ${BASH_VERSION}"
        else
                system_capabilities[has_bash_version]=0
                system_check_output[has_bash_version]="Bash ${BASH_VERSION} is too old (4.3+ required)."
        fi
}


check_supported_os() {
        local kernel_name
        local os_distro_id="unknown"
        local os_distro_like=""
        local os_distro_name="unknown"
        local os_version_id="unknown"
        local os_major_version=0
        local is_crostini=0
        local is_debian_derived=0

        kernel_name=$(uname -s)

        # REJECT NON-LINUX KERNELS (macOS, FreeBSD, ETC.) REGARDLESS OF OVERRIDE FLAGS
        if [[ "$kernel_name" != "Linux" ]] ; then
                system_capabilities[has_supported_os]=0
                system_check_output[has_supported_os]="Unsupported OS ($kernel_name). We apologize, but only native Linux is supported at this time."
                return
        fi

        # DETECT ChromeOS LINUX DEVELOPMENT ENVIRONMENT (Crostini)
        if [[ -d "/dev/.cros_milestone" || -f "/etc/apt/sources.list.d/cros.list" ]] ; then
                is_crostini=1
        fi

        if [[ ! -r /etc/os-release ]] ; then
                if (( allow_any_linux == 1 )) ; then
                        system_capabilities[has_supported_os]=1
                        system_check_output[has_supported_os]="Unidentified Linux distribution (allowed via --any-linux-distro)"
                elif [[ -f /etc/debian_version ]] ; then
                        if (( allow_any_debian == 1 )) ; then
                                system_capabilities[has_supported_os]=1
                                system_check_output[has_supported_os]="Unidentified Debian-based Linux (allowed via --any-debian-distro)"
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="Debian-based Linux detected (/etc/debian_version), but /etc/os-release is unreadable. Review the developer-only options in the header of $script_name (such as --any-debian-distro) and re-run."
                        fi
                else
                        system_capabilities[has_supported_os]=0
                        system_check_output[has_supported_os]="Unable to identify Linux distribution (/etc/os-release unreadable). Review the developer-only options in the header of $script_name (such as --any-linux-distro) and re-run."
                fi
                return
        fi

        # READ ID, ID_LIKE, NAME, AND VERSION_ID SAFELY IN A SUBSHELL
        # shellcheck source=/dev/null
        os_distro_id=$(. /etc/os-release && echo "${ID:-unknown}")
        # shellcheck source=/dev/null
        os_distro_like=$(. /etc/os-release && echo "${ID_LIKE:-}")
        # shellcheck source=/dev/null
        os_distro_name=$(. /etc/os-release && echo "${PRETTY_NAME:-${NAME:-unknown}}")
        # shellcheck source=/dev/null
        os_version_id=$(. /etc/os-release && echo "${VERSION_ID:-0}")
        os_major_version="${os_version_id%%.*}"

        # ENSURE MAJOR VERSION IS NUMERIC (HANDLES ROLLING/TESTING EDGE CASES)
        if ! [[ "$os_major_version" =~ ^[0-9]+$ ]] ; then
                os_major_version=0
        fi

        # DETECT DEBIAN / UBUNTU DERIVATIVES VIA ID, ID_LIKE, OR /etc/debian_version
        if [[ "$os_distro_id" == "debian" || "$os_distro_id" == "ubuntu" ]] || \
           [[ " $os_distro_like " == *" debian "* || " $os_distro_like " == *" ubuntu "* ]] || \
           [[ -f /etc/debian_version ]] ; then
                is_debian_derived=1
        fi

        case "$os_distro_id" in
                debian)
                        if (( os_major_version >= 12 )) || [[ "$os_version_id" == "0" && -f /etc/debian_version ]] ; then
                                system_capabilities[has_supported_os]=1
                                if (( is_crostini == 1 )) ; then
                                        system_check_output[has_supported_os]="$os_distro_name (ChromeOS Crostini)"
                                else
                                        system_check_output[has_supported_os]="$os_distro_name"
                                fi
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="$os_distro_name is too old. We apologize, but Debian 12 (Bookworm) or newer is required."
                        fi
                        ;;
                ubuntu)
                        if (( os_major_version >= 22 )) ; then
                                system_capabilities[has_supported_os]=1
                                system_check_output[has_supported_os]="$os_distro_name"
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="$os_distro_name is too old. We apologize, but Ubuntu 22.04 or newer is required."
                        fi
                        ;;
                linuxmint)
                        if (( os_major_version >= 21 )) ; then
                                system_capabilities[has_supported_os]=1
                                system_check_output[has_supported_os]="$os_distro_name"
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="$os_distro_name is too old. We apologize, but Linux Mint 21 or newer is required."
                        fi
                        ;;
                kali)
                        system_capabilities[has_supported_os]=1
                        system_check_output[has_supported_os]="$os_distro_name"
                        ;;
                pop)
                        if (( os_major_version >= 22 )) ; then
                                system_capabilities[has_supported_os]=1
                                system_check_output[has_supported_os]="$os_distro_name"
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="$os_distro_name is too old. We apologize, but Pop!_OS 22.04 or newer is required."
                        fi
                        ;;
                mx)
                        if (( os_major_version >= 23 )) || [[ "$os_version_id" == "0" ]] ; then
                                system_capabilities[has_supported_os]=1
                                system_check_output[has_supported_os]="$os_distro_name"
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="$os_distro_name is too old. We apologize, but MX Linux 23 or newer is required."
                        fi
                        ;;
                zorin)
                        if (( os_major_version >= 17 )) || [[ "$os_version_id" == "0" ]] ; then
                                system_capabilities[has_supported_os]=1
                                system_check_output[has_supported_os]="$os_distro_name"
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="$os_distro_name is too old. We apologize, but Zorin OS 17 or newer is required."
                        fi
                        ;;
                *)
                        if (( allow_any_linux == 1 )) ; then
                                system_capabilities[has_supported_os]=1
                                system_check_output[has_supported_os]="$os_distro_name ($os_distro_id) — allowed via --any-linux-distro"
                        elif (( is_debian_derived == 1 )) ; then
                                if (( allow_any_debian == 1 )) ; then
                                        system_capabilities[has_supported_os]=1
                                        system_check_output[has_supported_os]="$os_distro_name ($os_distro_id) — allowed via --any-debian-distro"
                                else
                                        system_capabilities[has_supported_os]=0
                                        system_check_output[has_supported_os]="$os_distro_name ($os_distro_id) appears to be Debian-based, but is not on our explicitly tested list. Please review the developer-only options in the header of $script_name (such as --any-debian-distro) and re-run."
                                fi
                        else
                                system_capabilities[has_supported_os]=0
                                system_check_output[has_supported_os]="$os_distro_name ($os_distro_id) is not an explicitly supported Linux distribution. Please review the developer-only options in the header of $script_name (such as --any-linux-distro) and re-run."
                        fi
                        ;;
        esac
}

check_disk_space() {
        # THRESHOLDS IN MiB FOR EASY INTEGER MATH WITH df -m
        # 8192 MiB = 8.0 GiB (~8.6 GB DECIMAL) SAFE CEILING INCLUDING ~1.1 GiB
        # WORST-CASE APT-GET DEPENDENCY OVERHEAD ON MINIMAL INSTALLATIONS
        local min_req_disk_total_mib=8192
        # IF $working_dir AND / ARE ON SEPARATE PARTITIONS:
        # / NEEDS ~4.7 GiB (/usr/share, /usr/lib, /usr/local, /var/cache/apt)
        # $working_dir NEEDS ~3.3 GiB (assets/downloads, assets/builds, assets/game_data)
        local min_req_disk_root_mib=4813
        local min_req_disk_work_mib=3379

        local root_dev work_dev
        local root_avail_mib work_avail_mib

        root_dev=$(df -P / | awk 'NR==2 {print $1}')
        work_dev=$(df -P "$working_dir" | awk 'NR==2 {print $1}')

        root_avail_mib=$(df -Pm / | awk 'NR==2 {print $4}')
        work_avail_mib=$(df -Pm "$working_dir" | awk 'NR==2 {print $4}')

        if [[ "$root_dev" == "$work_dev" ]] ; then
                # / AND $working_dir SHARE THE SAME FILESYSTEM
                if (( root_avail_mib >= min_req_disk_total_mib )) ; then
                        system_capabilities[has_disk_space]=1
                        system_check_output[has_disk_space]="${root_avail_mib} MiB free on ${root_dev} (required: ${min_req_disk_total_mib} MiB)"
                else
                        system_capabilities[has_disk_space]=0
                        system_check_output[has_disk_space]="Insufficient space on ${root_dev}: ${root_avail_mib} MiB free, ${min_req_disk_total_mib} MiB required."
                fi
        else
                # SEPARATE PARTITIONS (E.G., SEPARATE /home PARTITION)
                local disk_ok=1
                local msg=""

                if (( root_avail_mib < min_req_disk_root_mib )) ; then
                        disk_ok=0
                        msg+="Root filesystem (/) has ${root_avail_mib} MiB free (${min_req_disk_root_mib} MiB required). "
                fi

                if (( work_avail_mib < min_req_disk_work_mib )) ; then
                        disk_ok=0
                        msg+="Working directory ($working_dir) has ${work_avail_mib} MiB free (${min_req_disk_work_mib} MiB required)."
                fi

                if (( disk_ok == 1 )) ; then
                        system_capabilities[has_disk_space]=1
                        system_check_output[has_disk_space]="Root: ${root_avail_mib} MiB free; Working dir: ${work_avail_mib} MiB free"
                else
                        system_capabilities[has_disk_space]=0
                        system_check_output[has_disk_space]="$msg"
                fi
        fi
}

check_internet_access() {
        local internet_check_urls=(
                "https://github.com"
		"https://deponie.yamagi.org"
                "https://archive.org"
        )
        local failed_urls=()
        local needed_failed_mirrors=()
        local cached_offline_mirrors=()
        local core_internet_ok=1
        local probe_method=""
        local url reachable host filename mirror_needed

        if command -v wget >/dev/null 2>&1 ; then
                probe_method="wget"
        elif command -v curl >/dev/null 2>&1 ; then
                probe_method="curl"
        elif command -v python3 >/dev/null 2>&1 ; then
                probe_method="python3"
        else
                probe_method="dev_tcp"
        fi

        local attempt
        for url in "${internet_check_urls[@]}" ; do
                reachable=0
                for attempt in 1 2 3 ; do
                        case "$probe_method" in
                                wget)
                                        wget --quiet --timeout=10 --tries=1 \
                                                --max-redirect=5 -O /dev/null \
                                                "$url" >/dev/null 2>&1 && \
                                                reachable=1
                                        ;;
                                curl)
                                        curl -fsSL --connect-timeout 5 \
                                                --max-time 10 --range 0-0 \
                                                -o /dev/null "$url" \
                                                >/dev/null 2>&1 && reachable=1
                                        ;;
                                python3)
                                        python3 -c \
                                                "import urllib.request; urllib.request.urlopen('$url', timeout=10)" \
                                                >/dev/null 2>&1 && reachable=1
                                        ;;
                                dev_tcp)
                                        host="${url#https://}"
                                        host="${host%%/*}"
                                        timeout 5 bash -c \
                                                "exec 3<>/dev/tcp/${host}/443" \
                                                2>/dev/null && reachable=1
                                        ;;
                        esac


                        (( reachable == 1 )) && break
                        (( attempt < 3 )) && sleep 2
                done

                if (( reachable == 0 )) ; then
                        failed_urls+=("$url")
                        if [[ "$url" == *"github.com"* ]] ; then
                                core_internet_ok=0
                        else
                                # CHECK IF ASSET ON MIRROR NEEDS DOWNLOAD
                                mirror_needed=0
                                for filename in "${asset_download_order[@]}" ; do
                                        if [[ "${asset_files2urls[$filename]}" == "$url"* ]] ; then
                                                if ! verify_asset_md5 "$filename" ; then
                                                        mirror_needed=1
                                                        break
                                                fi
                                        fi
                                done
                                if (( mirror_needed == 1 )) ; then
                                        needed_failed_mirrors+=("$url")
                                else
                                        cached_offline_mirrors+=("$url")
                                fi
                        fi
                fi
        done

        if (( core_internet_ok == 1 && ${#needed_failed_mirrors[@]} == 0 )) ; then
                system_capabilities[has_internet_access]=1
                if (( ${#cached_offline_mirrors[@]} > 0 )) ; then
                        system_check_output[has_internet_access]="Online via $probe_method (offline mirror(s) skipped via verified local cache: ${cached_offline_mirrors[*]})"
                else
                        system_check_output[has_internet_access]="All required hosts reachable via $probe_method (${internet_check_urls[*]})"
                fi
        elif (( core_internet_ok == 1 && ${#needed_failed_mirrors[@]} > 0 )) ; then
                mirror_only_outage=1
                system_capabilities[has_internet_access]=0
                system_check_output[has_internet_access]="Internet is online, but external file mirror(s) needed for uncached files are unreachable: ${needed_failed_mirrors[*]}"
        else
                system_capabilities[has_internet_access]=0
                system_check_output[has_internet_access]="Unreachable host(s) via $probe_method: ${failed_urls[*]}"
        fi
}

check_enough_ram() {
        # ~3.5 GiB PHYSICAL RAM (ACCOUNTS FOR 4 GiB MACHINES WITH SHARED iGPU VRAM)
        local min_req_total_ram_mib=3584
        # 1.5 GiB AVAILABLE RAM + SWAP NEEDED RIGHT NOW FOR PARALLEL COMPILATION
        local min_req_avail_mem_mib=1536

        local total_ram_kib avail_ram_kib free_swap_kib
        local total_ram_mib avail_ram_mib usable_mem_mib

        total_ram_kib=$(awk '/^MemTotal:/ {print $2}' /proc/meminfo)
        avail_ram_kib=$(awk '/^MemAvailable:/ {print $2}' /proc/meminfo)
        free_swap_kib=$(awk '/^SwapFree:/ {print $2}' /proc/meminfo)

        total_ram_mib=$(( total_ram_kib / 1024 ))
        avail_ram_mib=$(( avail_ram_kib / 1024 ))
        usable_mem_mib=$(( (avail_ram_kib + free_swap_kib) / 1024 ))

        if (( total_ram_mib >= min_req_total_ram_mib && usable_mem_mib >= min_req_avail_mem_mib )) ; then
                system_capabilities[has_enough_ram]=1
                system_check_output[has_enough_ram]="${total_ram_mib} MiB total, ${avail_ram_mib} MiB available (required: ${min_req_total_ram_mib} MiB total / ${min_req_avail_mem_mib} MiB usable)"
        else
                system_capabilities[has_enough_ram]=0
                system_check_output[has_enough_ram]="Insufficient memory: ${total_ram_mib} MiB total, ${avail_ram_mib} MiB available, ${usable_mem_mib} MiB usable (required: ${min_req_total_ram_mib} MiB total / ${min_req_avail_mem_mib} MiB usable)."
        fi
}


check_display() {
        if [[ -n "${DISPLAY:-}" || -n "${WAYLAND_DISPLAY:-}" ]] ; then
                system_capabilities[has_display]=1
                system_check_output[has_display]="Active session detected (DISPLAY=${DISPLAY:-unset}, WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-unset})"
        else
                system_capabilities[has_display]=0
                system_check_output[has_display]="No DISPLAY or WAYLAND_DISPLAY set (headless/SSH session will fail GUI smoke tests)."
        fi
}


check_graphics() {
        if compgen -G "/dev/dri/renderD*" >/dev/null 2>&1 || compgen -G "/dev/dri/card*" >/dev/null 2>&1 ; then
                system_capabilities[has_graphics]=1
                system_check_output[has_graphics]="DRI device node(s) present in /dev/dri"
        else
                system_capabilities[has_graphics]=0
                system_check_output[has_graphics]="No hardware DRI devices found in /dev/dri (software rendering or headless environment)."
        fi
}


run_preflight_checks() {
        check_display
        check_graphics

        if [ "$run_system_checks" != "1" ] ; then
                return 0
        fi

        local system_check_order=(
                has_bash_version
                has_supported_os
                has_disk_space
                has_internet_access
                has_enough_ram
                has_display
                has_graphics
        )

        local -A system_check_names=(
                [has_bash_version]="Bash Shell Version (4.3+)"
                [has_supported_os]="Supported OS & Linux Distribution"
                [has_disk_space]="Minimum Free Disk Space"
                [has_internet_access]="External Internet Connectivity"
                [has_enough_ram]="Minimum System Memory (RAM)"
                [has_display]="Active Graphical Display Session"
                [has_graphics]="Hardware 3D Graphics Acceleration"
        )

        local critical_failures=0
        local check_name




        log_msg 1 "\n RUNNING PRE-FLIGHT SYSTEM CHECKS\n"

        check_bash_version
        check_supported_os
        check_disk_space
        check_internet_access
        check_enough_ram

        # PRINT PRE-FLIGHT SUMMARY (LEVEL 1+, OR LEVEL 0 IF A CHECK FAILED)
        local summary_level=1
        for check_name in "${system_check_order[@]}" ; do
                if [[ "${system_capabilities[$check_name]}" != "1" ]] && \
                   [[ "$check_name" == "has_bash_version" || "$check_name" == "has_supported_os" || "$check_name" == "has_disk_space" || "$check_name" == "has_internet_access" || "$check_name" == "has_enough_ram" ]] ; then
                        summary_level=0
                        break
                fi
        done

        log_msg "$summary_level" " ================================================================================"
        log_msg "$summary_level" "   PRE-FLIGHT SYSTEM CHECK SUMMARY"
        log_msg "$summary_level" " ================================================================================\n"

        for check_name in "${system_check_order[@]}" ; do
                if [ "${system_capabilities[$check_name]}" == "1" ] ; then
                        log_msg "$summary_level" " [PASS] ${system_check_names[$check_name]} ($check_name): ${system_check_output[$check_name]}"
                else
                        log_msg "$summary_level" " [FAIL] ${system_check_names[$check_name]} ($check_name): ${system_check_output[$check_name]}"
                        # TREAT OS, DISK, INTERNET, AND RAM AS HARD BLOCKERS
                        if [[ "$check_name" == "has_bash_version" || "$check_name" == "has_supported_os" || "$check_name" == "has_disk_space" || "$check_name" == "has_internet_access" || "$check_name" == "has_enough_ram" ]] ; then
                                critical_failures=$((critical_failures + 1))
                        fi
                fi
        done

        if (( critical_failures > 0 )) ; then
                if (( mirror_only_outage == 1 )) ; then
                        cat >&2 <<-'_mirror_outage_msg_'

			  NOTE: Your internet connection is working properly, and nothing is wrong
			  with your system.

			  However, one or more third-party Quake II file servers (deponie.yamagi.org
			  or archive.org) are temporarily unreachable or overloaded right now. Both
			  sites are community-run archives that experience occasional downtime.

			  No changes have been made to your system yet. Please wait a little while
			  and run this installer again—your setup will pick right up cleanly.

			_mirror_outage_msg_
                else
                        echo -e "\n ERROR: Pre-flight system checks failed with $critical_failures critical issue(s). Aborting installation.\n" >&2
                fi
                exit 1
        fi

        log_msg 1 "\n ALL CRITICAL SYSTEM CHECKS PASSED!\n"
        log_msg 1 "\n THIS SYSTEM CLEARED FOR TAKE OFF!\n"
}



################################################################################
#  INSTALL PREREQUISITES


install_prerequisites() {
        local sdl3_installed_ver sdl3_installed_prefix sdl3_candidate

        log_msg 1 "\n APT GET UPDATE\n"

        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" update

        log_msg 1 "\n APT GET PURGE QUAKE2 YAMAGI GAME DATA PACKAGER\n"

        local pkg
        local installed_legacy_pkgs=()
        for pkg in quake2 quake2-server yamagi-quake2 yamagi-quake2-core ; do
                if dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed" ; then
                        installed_legacy_pkgs+=("$pkg")
                fi
        done

        if (( ${#installed_legacy_pkgs[@]} > 0 )) ; then
                run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y purge "${installed_legacy_pkgs[@]}"
        else
                log_msg 1 " None of the legacy Quake II / game-data-packager packages are installed."
        fi
        log_msg 1 "\n APT GET INSTALL PREREQUISITES\n"

        # CHECK IF SDL3 DEVELOPMENT FILES ARE ALREADY INSTALLED (VIA apt OR /usr/local),
        # OTHERWISE INSTALL libsdl3-dev FROM apt IF AVAILABLE, OR FALL BACK TO SOURCE BUILD

        if PKG_CONFIG_PATH="$dir_local/lib/pkgconfig" pkg-config --exists sdl3 2>/dev/null ; then
                sdl3_installed_ver=$(PKG_CONFIG_PATH="$dir_local/lib/pkgconfig" pkg-config --modversion sdl3)
                sdl3_installed_prefix=$(PKG_CONFIG_PATH="$dir_local/lib/pkgconfig" pkg-config --variable=prefix sdl3)
                log_msg 1 "\n SDL3 ALREADY INSTALLED (version $sdl3_installed_ver at $sdl3_installed_prefix) — SKIPPING SOURCE BUILD\n"
                build_sdl3_from_source=0
        else
                sdl3_candidate=$(apt-cache policy libsdl3-dev 2>/dev/null | awk '/Candidate:/ {print $2}')

                log_msg 2 " SDL3 apt candidate: ${sdl3_candidate:-none}"

                if [[ -n "$sdl3_candidate" && "$sdl3_candidate" != "(none)" ]] ; then
                log_msg 1 "\n NATIVE SDL3 PACKAGE FOUND IN APT ..."
                        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y install libsdl3-dev
                        build_sdl3_from_source=0
                else
                        log_msg 1 "\n NATIVE SDL3 PACKAGE NOT IN APT ..."
                        build_sdl3_from_source=1
                fi
        fi

        # CORE BUILD TOOLS AND UTILITIES FIRST
        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y install \
                build-essential \
                cmake \
                desktop-file-utils \
                git \
                make \
                ninja-build \
                pkgconf \
                unzip

        # INTERNET UTILITIES
        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y install \
                curl \
                wget

        # CORE SYSTEM, COMPRESSION, AND NETWORKING LIBRARIES
        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y install \
                zlib1g-dev \
                libcurl4-openssl-dev \
                libdbus-1-dev \
                libudev-dev \
                liburing-dev \
                libusb-1.0-0-dev \
                libibus-1.0-dev

        # AUDIO LIBRARIES
        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y install \
                libasound2-dev \
                libjack-dev \
                libogg-dev \
                libopenal-dev \
                libpipewire-0.3-dev \
                libpulse-dev \
                libsndio-dev \
                libvorbis-dev

        # X11 AND WAYLAND WINDOWING LIBRARIES
        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y install \
                libdecor-0-dev \
                libwayland-dev \
                libx11-dev \
                libxcursor-dev \
                libxext-dev \
                libxfixes-dev \
                libxi-dev \
                libxkbcommon-dev \
                libxrandr-dev \
                libxss-dev \
                libxtst-dev

        # GRAPHICS, VULKAN, AND MESA LIBRARIES LAST (ISOLATED TO CATCH UBUNTU FREEZE)
        run_quietly_if_silent sudo DEBIAN_FRONTEND=noninteractive apt-get "${apt_opt[@]}" -y install \
                libvulkan-dev \
                libvulkan-volk-dev \
                libdrm-dev \
                libgbm-dev \
                libegl1-mesa-dev \
                libgl1-mesa-dev \
                libgles2-mesa-dev \
                libglu1-mesa-dev

        run_quietly_if_silent sudo ldconfig
}



################################################################################
#  BACKUP USER CONFIGS


backup_user_configs() {

        # SYMLINK CHECK AND DEFENSE
        if [[ -L "$user_yq2" && ! -d "$user_yq2" ]] ; then
                echo -e "\n ERROR: $user_yq2 is a broken symlink (-> $(readlink "$user_yq2"))." >&2
                echo -e " Fix or remove the broken symlink and re-run.\n" >&2
                exit 1
        fi

        [[ -d "$user_yq2" ]] || return 0

        local backup_ts
        backup_ts=$(date '+%Y%m%d-%H%M%S')

        local cfg_file dir_part base_part lower_base lower_path rel_dir
        local backup_dir="$user_yq2/backups/pre-install-$backup_ts"
        local backed_up=0

        while IFS= read -r -d '' cfg_file ; do
                dir_part="${cfg_file%/*}"
                base_part="${cfg_file##*/}"
                lower_base="${base_part,,}"
                lower_path="$dir_part/$lower_base"
                rel_dir="${dir_part#"$user_yq2"}"

                # BACK UP ORIGINAL UNMODIFIED FILE INTO TIMESTAMPED BACKUP SUBDIR
                mkdir "${v_opt[@]}" -p "${backup_dir}${rel_dir}"
                cp "${v_opt[@]}" -p "$cfg_file" \
                        "${backup_dir}${rel_dir}/${base_part}"
                backed_up=$((backed_up + 1))

                # STRIP \r FROM \r\n IN LEGACY WINDOWS FILES (PRESERVE SYMLINKS)
                if grep -q $'\r' "$cfg_file" ; then
                        sed -i --follow-symlinks 's/\r$//' "$cfg_file"
                fi

                # NORMALIZE MIXED/UPPERCASE *.CFG TO LOWERCASE ON LINUX
                if [[ "$base_part" != "$lower_base" ]] ; then
                        if [[ ! -e "$lower_path" ]] ; then
                                mv "${v_opt[@]}" "$cfg_file" "$lower_path"
                                config_install_notes+=(
                                        "Renamed ${rel_dir#/}/$base_part to $lower_base"
                                )
                        else
                                rm "${rm_v_opt[@]}" -f "$cfg_file"
                                config_install_notes+=(
                                        "Removed duplicate ${rel_dir#/}/$base_part (kept $lower_base)"
                                )
                        fi
                fi
        done < <(find -H "$user_yq2" -maxdepth 2 \( -type f -o -xtype f \) \
                -iname '*.cfg' ! -path "$user_yq2/backups/*" -print0)

        if (( backed_up > 0 )) ; then
                log_msg 1 "\n Backed up $backed_up existing config file(s) to $backup_dir\n"
                config_install_notes+=(
                        "Backed up $backed_up existing config(s) to $backup_dir"
                )
        fi
}



################################################################################
#  DIRECTORY PREP


prepare_directories() {

        log_msg 1 "\n DIRECTORY PREP\n"

        # REMOVE ANY EXISTING STAGING DIRECTORIES
        if [ -d "$builds" ] ; then
                rm "${rm_v_opt[@]}" -rf "${builds:?}"/*
        else
                mkdir "${v_opt[@]}" -p "$builds"
        fi

        # IF DOWNLOADS EXIST SAVE THEM TO CHECK LATER
        if [[ ! -d "$downloads" ]] ; then
                mkdir "${v_opt[@]}" -p "$downloads"
        fi


        if [ -d "$game_data" ] ; then
                rm "${rm_v_opt[@]}" -rf "${game_data:?}"/*
        else
                mkdir "${v_opt[@]}" -p "$game_data"
        fi

        if [ -d "$desktop_staging" ] ; then
                rm "${rm_v_opt[@]}" -rf "${desktop_staging:?}"/*
        else
                mkdir "${v_opt[@]}" -p "$desktop_staging"
        fi

        if [ -d "$user_mod_cfgs" ] ; then
                rm "${rm_v_opt[@]}" -rf "${user_mod_cfgs:?}"/*
        else
                mkdir "${v_opt[@]}" -p "$user_mod_cfgs"
        fi

        if [ -d "$dir_game_lib" ] ;    then sudo rm "${rm_v_opt[@]}" -rf "${dir_game_lib:?}"/* ;    fi
        if [ -d "$dir_game_share" ] ;  then sudo rm "${rm_v_opt[@]}" -rf "${dir_game_share:?}"/* ;  fi

        log_msg 1 "\n BUILDING DIRECTORY STRUCTURE\n"

        sudo mkdir "${v_opt[@]}" -p \
                "$dir_game_lib"/{3zb2,baseq2,ctf,rogue,smd,xatrix,zaero} \
                "$dir_game_share"/{3zb2,baseq2,ctf,docs,jugfull,rogue,smd,xatrix,zaero} \
                "$dir_game_share"/{baseq2,jugfull,rogue,smd,xatrix,zaero}/maps
}


################################################################################
#  DOWNLOAD GAME DATA


download_game_data() {
        local wget_progress="--progress=dot:giga"
        if (( verbosity == 0 )) ; then
                wget_progress="--quiet"
        fi
        local wget_retries=5
        local wget_max_attempts=3
        local wget_dns_timeout=20
        local wget_connect_timeout=30
        local wget_read_timeout=60
        local wget_waitretry=15
        local wget_sleep=5

        local cmd_wget=(
                wget
                "--continue"
                "$wget_progress"
                "--tries=$wget_retries"
                "--dns-timeout=$wget_dns_timeout"
                "--connect-timeout=$wget_connect_timeout"
                "--read-timeout=$wget_read_timeout"
                "--waitretry=$wget_waitretry"
                "--retry-connrefused"
                "--retry-on-host-error"
        )

        local filename url filepath expected_md5 actual_md5 attempt \
              download_verified expected_size actual_size

        cd_and_log "$downloads"

        for filename in "${asset_download_order[@]}"; do
                url="${asset_files2urls[$filename]}"
                filepath="$downloads/$filename"
                expected_md5="${asset_files2md5[$filename]}"


                expected_size="${download_sizes[$filename]:-}"

                # CHECK OWNERSHIP AND PERMISSIONS OF EXISTING FILES
                if [[ ! -w "$downloads" ]] || \
                   { [[ -e "$filepath" ]] && [[ ! -w "$filepath" ]]; } ; then
                        echo -e "\n [ERROR] Not writable: $filepath" >&2
                        echo -e "         Check ownership/perms on:" >&2
                        echo -e "         $downloads" >&2
                        exit 1
                fi

                # CHECK EXISTING FILE SIZE AND MD5 BEFORE DOWNLOADING
                if [[ -f "$filepath" ]] ; then
                        actual_size=$(stat -c '%s' -- "$filepath")
                        if [[ -n "$expected_size" ]] && \
                           (( actual_size < expected_size )) ; then
                                log_msg 1 "\n [INFO] PARTIAL FILE: $filename"
                                log_msg 1 "        Size: $actual_size / $expected_size"
                                log_msg 1 "        Resuming download..."
                        elif verify_asset_md5 "$filename" ; then
                                log_msg 1 "\n [OK] VERIFIED EXISTING FILE: $filename"
                                continue
                        else
                                actual_md5=$(md5sum "$filepath" \
                                        | awk '{print $1}')
                                echo -e "\n [WARN] Corrupt file: $filename" >&2
                                echo -e "        Expected MD5 : $expected_md5" >&2
                                echo -e "        Actual MD5   : $actual_md5" >&2
                                echo -e "        Deleting and re-downloading...\n" >&2
                                rm "${rm_v_opt[@]}" -f -- "$filepath"
                        fi
                fi

                log_msg 1 "\n DOWNLOAD $filename ($url)\n"

                attempt=1
                download_verified=0

                while (( attempt <= wget_max_attempts )); do
                        if "${cmd_wget[@]}" -O "$filepath" "$url" ; then
                                if verify_asset_md5 "$filename" ; then
                                        download_verified=1
                                        log_msg 1 "\n [OK] DOWNLOADED AND VERIFIED $filename"
                                        break
                                else
                                        actual_md5=$(md5sum "$filepath" | awk '{print $1}')
                                        echo -e "\n [ERROR] Downloaded file failed MD5 verification: $filename (attempt $attempt of $wget_max_attempts)" >&2
                                        echo -e "         Expected: $expected_md5" >&2
                                        echo -e "         Actual  : $actual_md5" >&2
                                        echo -e "         Removing corrupt download...\n" >&2
                                        rm "${rm_v_opt[@]}" -f "$filepath"
                                fi
                        else
                                echo -e "\n [WARN] Download interrupted for $filename (attempt $attempt of $wget_max_attempts)." >&2
                                echo -e "        Upstream servers (archive.org / deponie.yamagi.org) can be slow at times.\n" >&2
                        fi

                        if (( attempt >= wget_max_attempts )) ; then
                                cat >&2 <<-_download_failed_msg_

				  ERROR: Failed to download and verify:
				    File: $filename
				    URL : $url
				    MD5 : $expected_md5

				  After $wget_max_attempts attempt(s), the file either could not be retrieved or
				  repeatedly failed MD5 checksum verification. Any corrupt file has been removed.

				  Please check your network stability or try again later.

				_download_failed_msg_
                                exit 1
                        fi

                        log_msg 1 " RETRYING $filename ..."

                        sleep "$wget_sleep"
                        attempt=$((attempt + 1))
                done

                if (( download_verified == 1 )) ; then
                        log_msg 1 " PAUSE $wget_sleep SECONDS ..."
                        sleep "$wget_sleep"
                fi
        done
}



################################################################################
#  PREPARE GAME DATA

prepare_game_data() {
        # HIGH RES MODELS SKINS, TEXTURES, MONSTER FOOTSTEP SOUNDS

        cd_and_log "$downloads"

        sudo cp "${v_opt[@]}" -f footsteps.pkz models.zip textures.zip \
                "$dir_game_share/baseq2/"

        if [[ -f "$downloads/footsteps.pkz" ]] ; then
                mkdir "${v_opt[@]}" -p "$game_data/docs/footsteps/docs"
                unzip "${unzip_opt[@]}" -j -o "$downloads/footsteps.pkz" \
                        "LICENSE.txt" -d "$game_data/docs/footsteps/docs/"
        fi

        # CLEANUP
        if [ "$delete_downloads" == "1" ] ; then
                rm "${rm_v_opt[@]}" -f footsteps.pkz models.zip textures.zip
        fi

        # QUAKE II DATA WITH MUSIC JUGFULL ROGUE SMD AND XATRIX

        unzip "${unzip_opt[@]}" -o "$downloads/Quake 2.zip" -d "$game_data"

        # RESCUE EXAMPLE CTF SERVER CONFIG FOR USER ~/.yq2/ctf/ BEFORE PURGING CFGS
        if [[ -f "$game_data/Quake 2/ctf/server.cfg" ]] ; then
                mkdir "${v_opt[@]}" -p "$user_mod_cfgs/ctf"
                cp "${v_opt[@]}" -f "$game_data/Quake 2/ctf/server.cfg" \
                        "$user_mod_cfgs/ctf/server.cfg"
        fi

        rm "${rm_v_opt[@]}" -f "$game_data/Quake 2"/*{,/*}.{dll,exe,ini}
        rm "${rm_v_opt[@]}" -f "$game_data/Quake 2"/*/music/{0,1}{0..9}.ogg
        find "$game_data/Quake 2" -type f -iname '*.cfg' -delete

        mv "${v_opt[@]}" -f "$game_data/Quake 2"/* "$game_data/"
        rmdir "${v_opt[@]}" "$game_data/Quake 2"

        # IF WE CAN DELETE AS WE GO
        if [ "$delete_downloads" == "1" ] ; then
                rm "${rm_v_opt[@]}" -f "$downloads/Quake 2.zip"
        fi

        # INSTALL DOCS INTO CENTRALIZED LOCATION
        mkdir "${v_opt[@]}" -p \
                "$game_data/docs/baseq2/docs" \
                "$game_data/docs/q2_full_install/docs"

        if [ -d "$game_data/baseq2/docs" ] ; then
                mv "${v_opt[@]}" -f "$game_data/baseq2/docs/"* \
                        "$game_data/docs/baseq2/docs/"
                rmdir "${v_opt[@]}" "$game_data/baseq2/docs"
        fi

        cp "${v_opt[@]}" -f "$assets/Quake2_Keyboard_Map.pdf" \
                "$game_data/docs/baseq2/docs/"

        local doc
        for doc in LICENSE NOTICE README.md README.txt ; do
                if [[ -f "$working_dir/$doc" ]] ; then
                        cp "${v_opt[@]}" -f "$working_dir/$doc" \
                                "$game_data/docs/q2_full_install/docs/"
                fi
        done

}



################################################################################
#  INSTALL GAME DATA


install_game_data() {
        log_msg 1 "\n COPY GAME DATA TO GAME SHARE AND CLEAN UP\n"

        sudo cp "${v_opt[@]}" -rf "$game_data/"* "$dir_game_share/"

        # CLEANUP
        if [ "$delete_game_data" == "1" ] ; then
                rm "${rm_v_opt[@]}" -rf "$game_data"
        fi
}



################################################################################
#  BUILD SDL3 FROM SOURCE


build_sdl3() {
        local sdl_git_url="https://github.com/libsdl-org/SDL.git"

        if [ "$build_sdl3_from_source" == "1" ] ; then
                cd_and_log "$builds"

                rm "${rm_v_opt[@]}" -rf SDL
                git clone "${git_opt[@]}" --depth 1 "$sdl_git_url"
                cd_and_log SDL

                run_quietly_if_silent cmake -S . -B build -G Ninja \
                        -DCMAKE_BUILD_TYPE=Release \
                        -DCMAKE_INSTALL_PREFIX="$dir_local" \
                        -DSDL_SHARED=ON \
                        -DSDL_STATIC=OFF \
                        -DSDL_TEST_LIBRARY=OFF \
                        -DSDL_TESTS=OFF

                run_quietly_if_silent cmake --build build -j"$(($(nproc)+1))"

                run_quietly_if_silent sudo cmake --install build --prefix "$dir_local"

                run_quietly_if_silent sudo ldconfig

        else
                log_msg 1 "\n SKIPPING SDL3 SOURCE BUILD (INSTALLED VIA APT OR ALREADY PRESENT)\n"
        fi
}



################################################################################
#  GET, BUILD, AND INSTALL YAMAGI QUAKE II FROM SOURCE CODE


collect_yamagi_srcdocs() {
        local repo_name="$1"
        local target_srcdocs="$dir_game_share/docs/$repo_name/srcdocs"
        local -a doc_files=()

        # Collect top-level documentation files (excluding CMakeLists.txt)
        while IFS= read -r -d '' f ; do
                doc_files+=("$f")
        done < <(find . -maxdepth 1 -type f \
                \( -iname 'README*' -o -iname 'CHANGELOG*' -o -iname 'LICENSE*' -o -iname 'LISCENSE*' -o -iname '*.md' -o -iname '*.txt' \) \
                ! -iname 'CMakeLists.txt' -print0)

        # Special case: slightmechanicaldestruction keeps two extra text docs in src/
        if [[ "$repo_name" == "slightmechanicaldestruction" && -d "src" ]] ; then
                while IFS= read -r -d '' f ; do
                        doc_files+=("$f")
                done < <(find src -maxdepth 1 -type f -iname '*.txt' -print0)
        fi

        if (( ${#doc_files[@]} > 0 )) ; then
                sudo mkdir "${v_opt[@]}" -p "$target_srcdocs"
                sudo cp "${v_opt[@]}" -f "${doc_files[@]}" "$target_srcdocs/"
        fi

        # Special case: yquake2/doc/*.md goes into docs/yquake2/docs/
        if [[ "$repo_name" == "yquake2" && -d "doc" ]] ; then
                local -a yq2_docs=()
                while IFS= read -r -d '' f ; do
                        yq2_docs+=("$f")
                done < <(find doc -maxdepth 1 -type f -iname '*.md' -print0)

                if (( ${#yq2_docs[@]} > 0 )) ; then
                        sudo mkdir "${v_opt[@]}" -p "$dir_game_share/docs/yquake2/docs"
                        sudo cp "${v_opt[@]}" -f "${yq2_docs[@]}" "$dir_game_share/docs/yquake2/docs/"
                fi
        fi
}

build_and_install_yamagi() {
        local -A yamagi_names2urls=(
                [3zb2]="https://github.com/eremitecurmudgeon/3zb2.git"
                [ctf]="https://github.com/yquake2/ctf.git"
                [ref_gl4]="https://github.com/eremitecurmudgeon/ref_gl4.git"
                [ref_vk]="https://github.com/yquake2/ref_vk.git"
                [rogue]="https://github.com/yquake2/rogue.git"
                [slightmechanicaldestruction]="https://github.com/eremitecurmudgeon/slightmechanicaldestruction.git"
                [xatrix]="https://github.com/yquake2/xatrix.git"
                [yquake2]="https://github.com/yquake2/yquake2.git"
                [zaero]="https://github.com/yquake2/zaero.git"
        )
        local yamagi_name

        log_msg 1 "\n GETTING AND BUILDING YAMAGI SOURCE CODE\n" ; sleep 5
        for yamagi_name in "${!yamagi_names2urls[@]}" ; do

                log_msg 2 "\n --- Building Yamagi component: $yamagi_name (${yamagi_names2urls[$yamagi_name]}) ---"
                cd_and_log "$builds"
                git clone "${git_opt[@]}" "${yamagi_names2urls[$yamagi_name]}"
                cd_and_log "$yamagi_name"

                run_quietly_if_silent make clean
                run_quietly_if_silent env PKG_CONFIG_PATH="$dir_local/lib/pkgconfig" make -j"$(($(nproc)+1))" \
                        WITH_SDL3=yes \
                        WITH_SYSTEMWIDE=yes \
                        WITH_SYSTEMDATADIR="$dir_game_share" \
                        WITH_SYSTEMLIBDIR="$dir_game_lib"


                if [[ "$yamagi_name" == "ref_gl4" || "$yamagi_name" == "ref_vk" ]] ; then

                        sudo cp "${v_opt[@]}" "$builds/$yamagi_name/release/$yamagi_name.so" "$dir_game_lib/"
                        sudo chmod "${chmod_v_opt[@]}" 755 "$dir_game_lib/$yamagi_name.so"

                elif [[ "$yamagi_name" == "yquake2" ]] ; then

                        cd_and_log "$builds/$yamagi_name"

                        sudo cp "${v_opt[@]}" -rf release/*                   "$dir_game_lib/"
                        sudo cp "${v_opt[@]}" -f  stuff/mapfixes/baseq2/*     "$dir_game_share/baseq2/maps/"
                        sudo cp "${v_opt[@]}" -f  stuff/mapfixes/juggernaut/* "$dir_game_share/jugfull/maps/"
                        sudo cp "${v_opt[@]}" -rf stuff/models                "$dir_game_share/baseq2/"
                        sudo cp "${v_opt[@]}" -f  stuff/yq2.cfg               "$dir_game_share/baseq2/"

                        sudo chmod "${chmod_v_opt[@]}" 755 "$dir_game_lib"/*{,/*}.so

                elif [[ "$yamagi_name" == "3zb2" ]] ; then

                        cd_and_log "$builds/$yamagi_name"

                        sudo cp "${v_opt[@]}" -rf release/game.so                "$dir_game_lib/$yamagi_name/"
                        sudo cp "${v_opt[@]}" -rf misc/{3ZBMaps.lst,chctf,chdtm} "$dir_game_share/$yamagi_name/"

                        cd_and_log "$dir_game_share"

                        sudo unzip "${unzip_opt[@]}" -o "$builds/$yamagi_name/misc/assets.zip"

                        if [[ -d "$dir_game_share/3zb2/User Guide" ]] ; then
                                sudo mkdir "${v_opt[@]}" -p \
                                        "$dir_game_share/docs/3zb2/docs"
                                sudo rm "${rm_v_opt[@]}" -rf \
                                        "$dir_game_share/docs/3zb2/docs/User Guide"
                                sudo mv "${v_opt[@]}" \
                                        "$dir_game_share/3zb2/User Guide" \
                                        "$dir_game_share/docs/3zb2/docs/"
                        fi

                        sudo mv "${v_opt[@]}" -f  "$dir_game_share/$yamagi_name/3ZBMaps.lst" "$dir_game_share/$yamagi_name/3zbmaps.lst"

                        # STAGE ALL 3ZB2 *.CFG FILES FOR USER ~/.yq2/3zb2/ (KEEP OUT OF /usr/share)
                        mkdir "${v_opt[@]}" -p "$user_mod_cfgs/3zb2"
                        local zb_cfg zb_base
                        while IFS= read -r -d '' zb_cfg ; do
                                zb_base="${zb_cfg##*/}"
                                sudo install "${v_opt[@]}" -m 0644 -o "$USER" -g "$(id -gn)" \
                                        "$zb_cfg" "$user_mod_cfgs/3zb2/${zb_base,,}"
                                sudo rm "${rm_v_opt[@]}" -f "$zb_cfg"
                        done < <(find "$dir_game_share/$yamagi_name" -maxdepth 1 -type f \
                                -iname '*.cfg' -print0)
                else
                        local target_mod_dir="$yamagi_name"
                        [[ "$yamagi_name" == "slightmechanicaldestruction" ]] && target_mod_dir="smd"

                        cd_and_log "$builds/$yamagi_name"

                        sudo cp "${v_opt[@]}" -f release/game.so "$dir_game_lib/$target_mod_dir/"

                        if [ -d stuff/mapfixes ] ; then
                                sudo cp "${v_opt[@]}" -f stuff/mapfixes/* "$dir_game_share/$target_mod_dir/maps/"
                        fi
                fi

                cd_and_log "$builds/$yamagi_name"
                collect_yamagi_srcdocs "$yamagi_name"

        done

}



################################################################################
#  INSTALL USER CONFIGS

install_user_configs() {
        log_msg 1 " USER HOME:  $user_home"
        log_msg 1 " USER YQ2 :  $user_yq2"

        cd_and_log "$working_dir"

        # SYMLINK CHECK AND DEFENSE
        if [[ -L "$user_yq2" && ! -d "$user_yq2" ]] ; then
                echo -e "\n ERROR: $user_yq2 is a broken symlink (-> $(readlink "$user_yq2"))." >&2
                echo -e " Fix or remove the broken symlink and re-run.\n" >&2
                exit 1
        fi

        # ENSURE ALL GAME AND MOD SUBDIRECTORIES EXIST IN ~/.yq2
        mkdir "${v_opt[@]}" -p \
                "$user_yq2"/{3zb2,baseq2,ctf,jugfull,rogue,smd,xatrix,zaero}

        # INSTALL MOD-SPECIFIC USER CONFIGS (3zb2, ctf) IF NOT ALREADY PRESENT
        local mod_name mod_cfg_src mod_cfg_dst
        for mod_name in 3zb2 ctf ; do
                if [[ -d "$user_mod_cfgs/$mod_name" ]] ; then
                        for mod_cfg_src in "$user_mod_cfgs/$mod_name"/*.cfg ; do
                                [[ -f "$mod_cfg_src" ]] || continue
                                mod_cfg_dst="$user_yq2/$mod_name/${mod_cfg_src##*/}"
                                if [[ ! -f "$mod_cfg_dst" ]] ; then
                                        cp "${v_opt[@]}" "$mod_cfg_src" "$mod_cfg_dst"
                                        config_install_notes+=(
                                                "Installed default $mod_name/${mod_cfg_src##*/} into $user_yq2/$mod_name/"
                                        )
                                else
                                        config_install_notes+=(
                                                "Existing $mod_name/${mod_cfg_src##*/} left untouched."
                                        )
                                fi
                        done
                fi
        done

        local base_cfg="$user_yq2/baseq2/config.cfg"
        local auto_cfg="$user_yq2/baseq2/autoexec.cfg"

        # CASE 1: FRESH INSTALL (NEITHER config.cfg NOR autoexec.cfg EXISTS)
        if [[ ! -f "$base_cfg" && ! -f "$auto_cfg" ]] ; then
                cp "${v_opt[@]}" "$game_configs/config.cfg" "$base_cfg"
                cp "${v_opt[@]}" "$game_configs/autoexec.cfg" "$auto_cfg"
                config_install_notes+=(
                        "Installed default baseq2/config.cfg and autoexec.cfg"
                )
                return 0
        fi

        # CHECK IF EXISTING CONFIGS ALREADY CONTAIN YAMAGI-SPECIFIC CVARS
        local marker_cvars='aimfix|g_monsterfootsteps|r_retexturing|vid_renderer'
        marker_cvars+='|s_occlusion_strength|s_reverb_preset|gl4_intensity'
        marker_cvars+='|vk_underwater|vk_postprocess'
        local yamagi_marker_regex="^[[:space:]]*(set[[:space:]]+)?($marker_cvars)([[:space:]]|$)"
        local has_yamagi_tuning=0

        if [[ -f "$base_cfg" ]] && grep -Eiq "$yamagi_marker_regex" "$base_cfg"
        then
                has_yamagi_tuning=1
        fi
        if [[ -f "$auto_cfg" ]] && grep -Eiq "$yamagi_marker_regex" "$auto_cfg"
        then
                has_yamagi_tuning=1
        fi

        # CASE 2: POWER USER ALREADY TUNED YAMAGI — LEAVE UNTOUCHED
        if (( has_yamagi_tuning == 1 )) ; then
                log_msg 1 " Existing Yamagi config detected — leaving untouched."
                config_install_notes+=(
                        "Existing Yamagi Quake II config in $user_yq2/baseq2/ left untouched."
                )
                return 0
        fi

        # CASE 3: LEGACY / VANILLA CONFIG — APPEND ENHANCEMENTS TO autoexec.cfg
        # (ORIGINAL FILES WERE ALREADY ARCHIVED BY backup_user_configs)
        local had_auto_cfg=0
        if [[ -f "$auto_cfg" ]] ; then
                had_auto_cfg=1
        fi

        local -a recommended_cvars=(
                'aimfix|1|Fix vanilla Quake II crosshair bullet drift'
                'g_monsterfootsteps|1|Enable Yamagi monster footstep sounds'
                'g_disruptor|1|Ground Zero: enable cut Disruptor weapon'
                'r_retexturing|1|Enable high-resolution textures and models'
                'r_polyblend|1|Screen flash on damage / item pickup (Vulkan)'
                'vk_device|-1|Prefer first discrete GPU (-1 = auto)'
                'vk_postprocess|1|Enable Vulkan color/gamma post-processing'
                'vk_sampleshading|1|Enable MSAA sample shading in Vulkan'
                'vk_texturemode|VK_MIPMAP_LINEAR|Trilinear texture filtering'
                'vk_underwater|1|Underwater screen warp effect (Vulkan)'
                'ogg_enable|1|Enable Yamagi OGG soundtrack'
                's_openal|1|Enable OpenAL 3D positional audio'
                's_underwater|1|Enable OpenAL underwater audio filter'
                's_occlusion_strength|0.5|Muffle sounds behind walls and doors'
                's_reverb_preset|-2|Automatic environmental reverb'
                's_doppler|1|Enable Doppler pitch shift'
        )

        local added_count=0
        local entry cvar val desc
        for entry in "${recommended_cvars[@]}" ; do
                IFS='|' read -r cvar val desc <<< "$entry"

                # SKIP IF PRESENT IN EITHER EXISTING config.cfg OR autoexec.cfg
                if [[ -f "$base_cfg" ]] && \
                   grep -Eiq "^[[:space:]]*(set[[:space:]]+)?${cvar}([[:space:]]|$)" \
                   "$base_cfg" ; then
                        continue
                fi
                if [[ -f "$auto_cfg" ]] && \
                   grep -Eiq "^[[:space:]]*(set[[:space:]]+)?${cvar}([[:space:]]|$)" \
                   "$auto_cfg" ; then
                        continue
                fi
                if (( added_count == 0 )) ; then
                        if (( had_auto_cfg == 1 )) ; then
                                echo "" >> "$auto_cfg"
                        fi
                        {
                                echo "// Added by Yamagi Quake II Installer"
                                echo "// (existing bindings and settings preserved)"
                        } >> "$auto_cfg"
                fi
                printf 'set %-22s "%s"  // %s\n' "$cvar" "$val" "$desc" \
                        >> "$auto_cfg"
                added_count=$((added_count + 1))
        done

        if (( added_count > 0 )) ; then
                config_install_notes+=(
                        "Appended $added_count Yamagi setting(s) to $auto_cfg"
                )
        else
                config_install_notes+=(
                        "All recommended Yamagi settings already present in $auto_cfg"
                )
        fi
}



################################################################################
#  REFRESH MENU CACHE


refresh_desktop_caches() {
        if command -v gtk-update-icon-cache >/dev/null 2>&1 ; then
                run_quietly_if_silent sudo gtk-update-icon-cache -f -t "$system_icon_theme" || true
        fi

        if command -v update-desktop-database >/dev/null 2>&1 ; then
                run_quietly_if_silent sudo update-desktop-database "$system_desktop_entries" || true
        fi

        # REFRESH ACTIVE USER DESKTOP MENU CACHE (KDE PLASMA / XDG)
        if command -v kbuildsycoca6 >/dev/null 2>&1 ; then
                kbuildsycoca6 --noincremental >/dev/null 2>&1 || true
        elif command -v kbuildsycoca5 >/dev/null 2>&1 ; then
                kbuildsycoca5 --noincremental >/dev/null 2>&1 || true
        fi
}



################################################################################
#  MAKE AND INSTALL DESKTOP ENTRIES AND INSTALL ICONS


install_desktop_entries() {
        local -A desktop_dirs2comments=(
                [3zb2]="Bots for Deathmatches or Capture The Flag"
                [3zb2-html]="HTML Document"
                [baseq2]="The Classic First Person Shooter"
                [ctf]="Team Play for Quake II"
                [jugfull]="Unofficial Quake II Mod"
                [rogue]="Quake II: Mission Pack 2: Ground Zero"
                [smd]="Unofficial Quake II Mod"
                [xatrix]="Quake II Mission Pack 1: The Reckoning"
                [zaero]="Unofficial Quake II Mod"
        )

        local guide_url="file://$dir_game_share/docs/3zb2/docs"
        guide_url+="/User%%20Guide/3rd%%20Zigock%%20II%%20Users%%20Guide"
        guide_url+="%%20v0.93.htm"

        local -A desktop_dirs2manualpath=(
                [3zb2-html]="$guide_url"
        )

        local gnome_schema="org.gnome.desktop.app-folders"
        local gnome_folder_path="/org/gnome/desktop/app-folders/folders/Games/"
        local dir_name current_folders new_folders

        sudo mkdir "${v_opt[@]}" -p "$system_icons"

        # REMOVE ANY EXISTING DESKTOP ENTRIES AND ICONS
        sudo rm "${rm_v_opt[@]}" -f "$system_icons"/quake2*.svg "$system_desktop_entries"/quake2*.desktop

        # INSTALL ICONS FIRST AND UPDATE HICOLOR ICON CACHE
        sudo install "${v_opt[@]}" -D -m 0644 "$icon_sources"/quake2-*.svg -t "$system_icons"/


        # CREATE SYMLINK SO quake2 CAN ALSO BE LAUNCHED FROM TERMINAL
        sudo ln -sf "$dir_game_lib/quake2" "$bin_symlink"

        for dir_name in "${!desktop_dirs2names[@]}" ; do

                if [ "$dir_name" == "3zb2-html" ] ; then

                        cat <<- _desktop_html_entry_ > "$desktop_staging"/quake2-"$dir_name".desktop
			[Desktop Entry]
			Type=Application
			Name=${desktop_dirs2names[$dir_name]}
			Icon=quake2-docs
			Categories=Game;ActionGame;
			Exec=xdg-open "${desktop_dirs2manualpath[$dir_name]}"
			_desktop_html_entry_

                elif [ "$dir_name" == "baseq2" ] ; then

                        cat <<- _desktop_app_entry_ > "$desktop_staging"/quake2-"$dir_name".desktop
			[Desktop Entry]
			Type=Application
			Name=${desktop_dirs2names[$dir_name]}
			Comment=${desktop_dirs2comments[$dir_name]}
			Icon=quake2-$dir_name
			Categories=Game;ActionGame;
			Keywords=first person shooter;fps;3d;deathmatch;quake ii;
			Exec=$dir_game_lib/quake2
			_desktop_app_entry_

                else

                        cat <<- _desktop_app_entry_ > "$desktop_staging"/quake2-"$dir_name".desktop
			[Desktop Entry]
			Type=Application
			Name=${desktop_dirs2names[$dir_name]}
			Comment=${desktop_dirs2comments[$dir_name]}
			Icon=quake2-$dir_name
			Categories=Game;ActionGame;
			Keywords=first person shooter;fps;3d;deathmatch;quake ii;
			Exec=$dir_game_lib/quake2 +set game $dir_name
			_desktop_app_entry_

                fi

        done

        # ADDED KEYBOARD MAP PDF FILE
        cat <<- _desktop_pdf_entry_ > "$desktop_staging"/quake2-baseq2-pdf.desktop
	[Desktop Entry]
	Type=Application
	Name=Quake II Keyboard Map
	Icon=quake2-docs
	Categories=Game;ActionGame;
	Exec=xdg-open "$dir_game_share/docs/baseq2/docs/Quake2_Keyboard_Map.pdf"
	_desktop_pdf_entry_


        # ADDED ALL QUAKE II DOCUMENTS FOLDER ENTRY
        cat <<- _desktop_docs_dir_entry_ > "$desktop_staging"/quake2-docs.desktop
	[Desktop Entry]
	Type=Application
	Name=All Quake II Documents
	Icon=quake2-docs
	Categories=Game;ActionGame;
	Exec=xdg-open "$dir_game_share/docs"
	_desktop_docs_dir_entry_

        # VALIDATE AND INSTALL DESKTOP FILES
        run_quietly_if_silent sudo /usr/bin/desktop-file-install --mode=0755 --dir="$system_desktop_entries" "$desktop_staging"/quake2-*.desktop

        refresh_desktop_caches

        # CONFIGURE GNOME APP GRID 'Games' FOLDER SO GAME-CATEGORY ENTRIES GROUP CLEANLY ON UBUNTU
        if command -v gsettings >/dev/null 2>&1 && \
                gsettings writable "$gnome_schema" folder-children >/dev/null 2>&1
        then
                log_msg 1 "\n CONFIGURING GNOME GAMES APP FOLDER\n"

                # ADD 'Games' TO folder-children IF NOT ALREADY PRESENT
                current_folders=$(gsettings get "$gnome_schema" folder-children)
                if [[ "$current_folders" != *"'Games'"* ]]; then
                        if [[ "$current_folders" == "@as []" ]]; then
                                new_folders="['Games']"
                        else
                                new_folders="${current_folders%]*}, 'Games']"
                        fi

                        gsettings set "$gnome_schema" folder-children "$new_folders"
                fi

                # CONFIGURE THE Games FOLDER TO CAPTURE ALL Game-CATEGORY .desktop FILES
                gsettings set "${gnome_schema}.folder:${gnome_folder_path}" name 'Games'
                gsettings set "${gnome_schema}.folder:${gnome_folder_path}" categories "['Game']"
        fi
}



################################################################################
#  NORMALIZE PERMISSIONS AND OWNERSHIP

normalize_permissions() {
        log_msg 1 "\n NORMALIZING GAME FILE AND DIRECTORY PERMISSIONS\n"

        sudo chown -R root:root "$dir_game_share" "$dir_game_lib"
        sudo find "$dir_game_share" "$dir_game_lib" -type d -exec chmod "${chmod_v_opt[@]}" 0755 {} +
        sudo find "$dir_game_share" -type f -exec chmod "${chmod_v_opt[@]}" 0644 {} +
        sudo find "$dir_game_lib" -type f -exec chmod "${chmod_v_opt[@]}" 0755 {} +
}


################################################################################
#  SMOKE TEST FUNCTIONS

run_smoke_cmd() {
        local test_key="$1"
        local expect_regex="$2"
        shift 2
        local cmd_out rc=0

        cmd_out=$(timeout 30s "$@" </dev/null 2>&1) || rc=$?
        sleep 1

        if (( rc == 0 )) && \
           { [[ -z "$expect_regex" ]] || printf '%s\n' "$cmd_out" | grep -Eq "$expect_regex" ; } ; then
                smoketest_status["$test_key"]="PASS"
                smoketest_output["$test_key"]="OK"
        elif (( rc == 124 )) ; then
                smoketest_status["$test_key"]="FAIL"
                smoketest_output["$test_key"]="Timed out after 30s"
                smoketest_failures=$((smoketest_failures + 1))
        elif (( rc == 0 )) ; then
                smoketest_status["$test_key"]="FAIL"
                smoketest_output["$test_key"]=$(printf '%s\n' "$cmd_out" | \
                        grep -E 'Sys_LoadLibrary failed|Failed to load|Error:|ERROR:' | tail -n 1 || true)
                [[ -z "${smoketest_output[$test_key]}" ]] && \
                        smoketest_output["$test_key"]="Did not match expected output: $expect_regex"
                smoketest_failures=$((smoketest_failures + 1))
        else
                smoketest_status["$test_key"]="FAIL"
                smoketest_output["$test_key"]=$(printf '%s\n' "$cmd_out" | \
                        grep -E 'Error:|ERROR:|Failed to load|failed|Couldn'\''t' | tail -n 1 || true)
                [[ -z "${smoketest_output[$test_key]}" ]] && \
                        smoketest_output["$test_key"]="Exit code $rc"
                smoketest_failures=$((smoketest_failures + 1))
        fi
}

run_smoke_tests() {
        if [ "$run_smoketest" != "1" ] ; then
                return 0
        fi
        local smoketest_order=(
                sdl3_linkage
                missing_libs
                quake2_symlink
                share_file_perms
                share_dir_perms
                share_cfg_layout
                user_cfg_layout
                desktop_validate
                system_icons
                renderer_gl4
                renderer_vk
                mod_3zb2
                mod_ctf
                mod_jugfull
                mod_rogue
                mod_smd
                mod_xatrix
                mod_zaero
        )

        local -A smoketest_names=(
                [sdl3_linkage]="SDL3 Dynamic Linkage"
                [missing_libs]="Shared Library Resolution (No Missing Deps)"
                [quake2_symlink]="Quake II Binary in PATH"
                [share_file_perms]="Game Data File Permissions (0644)"
                [share_dir_perms]="Game Data Directory Permissions (0755)"
                [share_cfg_layout]="System Config Isolation (Only yq2.cfg)"
                [user_cfg_layout]="User Config Directories & Mod Configs"
                [desktop_validate]="Desktop Entry Validation"
                [system_icons]="System SVG Icons Installed"
                [renderer_gl4]="Quake II OpenGL 4 Renderer"
                [renderer_vk]="Quake II Vulkan Renderer"
                [mod_3zb2]="${desktop_dirs2names[3zb2]}"
                [mod_ctf]="${desktop_dirs2names[ctf]}"
                [mod_jugfull]="${desktop_dirs2names[jugfull]}"
                [mod_rogue]="${desktop_dirs2names[rogue]}"
                [mod_smd]="${desktop_dirs2names[smd]}"
                [mod_xatrix]="${desktop_dirs2names[xatrix]}"
                [mod_zaero]="${desktop_dirs2names[zaero]}"
        )

        local   bad_dirs \
                bad_files \
                desktop_ok \
                dir_name \
                gui_test \
                missing_so \
                mod \
                smoke_vid_args \
                stray_cfgs \
                test_name \
                user_cfg_err

        if [ "$sabotage" == "1" ] ; then
                if [[ "${system_capabilities[has_display]}" != "1" ]] ; then
                        echo " ERROR: --sabotage requires an active graphical display to verify mod/renderer failure detection." >&2
                        exit 1
                fi

                print_sabotage

                echo -e " SABOTAGE ENABLED: intentionally corrupting Zaero and Vulkan renderer for smoke test verification...\n"

                sleep 45 # Make 'em wait long enough to read the lyrics, and the message.

                sudo mv "$dir_game_lib/zaero/game.so" "$dir_game_lib/zaero/game.so.sabotaged"
                sudo truncate -s 0 "$dir_game_lib/ref_vk.so"

        fi

        log_msg 1 "\n RUNNING POST-INSTALL SMOKE TEST\n"

        # BINARY, LIBRARY, AND LINKAGE CHECKS (ALWAYS RUN, EVEN HEADLESS)
        log_msg 1 " Checking SDL3 linkage and shared libraries..."
        local sdl3_ldd
        sdl3_ldd=$(ldd "$dir_game_lib/quake2" "$dir_game_lib"/*.so \
                2>/dev/null | grep "libSDL3" | head -n 1 || true)
        if [[ -n "$sdl3_ldd" ]] ; then
                smoketest_status[sdl3_linkage]="PASS"
                smoketest_output[sdl3_linkage]=$(awk '{print $1 " => " $3}' \
                        <<< "$sdl3_ldd")
        else
                smoketest_status[sdl3_linkage]="FAIL"
                smoketest_output[sdl3_linkage]="libSDL3 not linked in $dir_game_lib"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        missing_so=$(ldd "$dir_game_lib/quake2" "$dir_game_lib"/*.so "$dir_game_lib"/*/*.so 2>/dev/null | grep "not found" || true)
        if [[ -z "$missing_so" ]] ; then
                smoketest_status[missing_libs]="PASS"
                smoketest_output[missing_libs]="All shared libraries resolved"
        else
                smoketest_status[missing_libs]="FAIL"
                smoketest_output[missing_libs]="Missing libraries detected"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        if [[ -x "$bin_symlink" ]] && command -v quake2 >/dev/null 2>&1 ; then
                smoketest_status[quake2_symlink]="PASS"
                smoketest_output[quake2_symlink]="Symlink resolves to $(readlink -f "$bin_symlink" || true)"
        else
                smoketest_status[quake2_symlink]="FAIL"
                smoketest_output[quake2_symlink]="$bin_symlink missing or not in PATH"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        # FILE AND DIRECTORY PERMISSION CHECKS
        bad_files=$(find "$dir_game_share" -type f ! -perm 0644 | head -n 1)
        if [[ -z "$bad_files" ]] ; then
                smoketest_status[share_file_perms]="PASS"
                smoketest_output[share_file_perms]="All files 0644"
        else
                smoketest_status[share_file_perms]="FAIL"
                smoketest_output[share_file_perms]="Unexpected permissions on $bad_files"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        bad_dirs=$(find "$dir_game_share" -type d ! -perm 0755 | head -n 1)
        if [[ -z "$bad_dirs" ]] ; then
                smoketest_status[share_dir_perms]="PASS"
                smoketest_output[share_dir_perms]="All directories 0755"
        else
                smoketest_status[share_dir_perms]="FAIL"
                smoketest_output[share_dir_perms]="Unexpected permissions on $bad_dirs"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        # SYSTEM AND USER CONFIG LAYOUT CHECKS
        stray_cfgs=$(find "$dir_game_share" -type f -iname '*.cfg' \
                ! -path "$dir_game_share/baseq2/yq2.cfg" | head -n 1)
        if [[ -f "$dir_game_share/baseq2/yq2.cfg" && -z "$stray_cfgs" ]] ; then
                smoketest_status[share_cfg_layout]="PASS"
                smoketest_output[share_cfg_layout]="Only baseq2/yq2.cfg present in $dir_game_share"
        elif [[ ! -f "$dir_game_share/baseq2/yq2.cfg" ]] ; then
                smoketest_status[share_cfg_layout]="FAIL"
                smoketest_output[share_cfg_layout]="Missing $dir_game_share/baseq2/yq2.cfg"
                smoketest_failures=$((smoketest_failures + 1))
        else
                smoketest_status[share_cfg_layout]="FAIL"
                smoketest_output[share_cfg_layout]="Unexpected config in system share: $stray_cfgs"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        user_cfg_err=""
        for dir_name in 3zb2 baseq2 ctf jugfull rogue smd xatrix zaero ; do
                if [[ ! -d "$user_yq2/$dir_name" ]] ; then
                        user_cfg_err="Missing $user_yq2/$dir_name"
                        break
                fi
        done
        if [[ -z "$user_cfg_err" && ! -f "$user_yq2/3zb2/3zbconfig.cfg" ]] ; then
                user_cfg_err="Missing $user_yq2/3zb2/3zbconfig.cfg"
        fi
        if [[ -z "$user_cfg_err" && ! -f "$user_yq2/ctf/server.cfg" ]] ; then
                user_cfg_err="Missing $user_yq2/ctf/server.cfg"
        fi
        if [[ -z "$user_cfg_err" ]] ; then
                local upper_cfg
                upper_cfg=$(find -H "$user_yq2" -maxdepth 2 \
                        \( -type f -o -xtype f \) -iname '*.cfg' \
                        ! -name '*.cfg' ! -path "$user_yq2/backups/*" \
                        -print | head -n 1)
                if [[ -n "$upper_cfg" ]] ; then
                        user_cfg_err="Non-lowercase config filename: $upper_cfg"
                fi
        fi
        if [[ -z "$user_cfg_err" ]] ; then
                smoketest_status[user_cfg_layout]="PASS"
                smoketest_output[user_cfg_layout]="All 8 dirs, 3zbconfig.cfg, and ctf/server.cfg OK"
        else
                smoketest_status[user_cfg_layout]="FAIL"
                smoketest_output[user_cfg_layout]="$user_cfg_err"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        # DESKTOP ENTRIES AND SVG ICONS CHECK
        desktop_ok=1
        for dir_name in "${!desktop_dirs2names[@]}" baseq2-pdf docs ; do
                if [[ ! -f "$system_desktop_entries/quake2-$dir_name.desktop" ]] || \
                   ! desktop-file-validate "$system_desktop_entries/quake2-$dir_name.desktop" >/dev/null 2>&1 ; then
                        desktop_ok=0
                fi
        done
        if [[ "$desktop_ok" == "1" ]] ; then
                smoketest_status[desktop_validate]="PASS"
                smoketest_output[desktop_validate]="All .desktop entries valid"
        else
                smoketest_status[desktop_validate]="FAIL"
                smoketest_output[desktop_validate]="One or more .desktop files missing or invalid"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        if compgen -G "$system_icons/quake2-*.svg" >/dev/null 2>&1 ; then
                smoketest_status[system_icons]="PASS"
                smoketest_output[system_icons]="SVG icons present in $system_icons"
        else
                smoketest_status[system_icons]="FAIL"
                smoketest_output[system_icons]="Missing SVG icons in $system_icons"
                smoketest_failures=$((smoketest_failures + 1))
        fi

        # RENDERER AND MOD RUNTIME CHECKS (ADAPT TO has_display AND has_graphics)
        if [[ "${system_capabilities[has_display]}" == "1" ]] ; then
                local smoke_cfgdir=".yq2_smoketest"
                local -a smoke_base_args=(-cfgdir "$smoke_cfgdir")

                rm -rf "${user_home:?}/${smoke_cfgdir}"

                smoke_vid_args=()
                if [[ "${system_capabilities[has_graphics]}" == "0" ]] ; then
                        log_msg 1 " No hardware DRI device detected; testing mods with software renderer..."
                        smoke_vid_args=(+set vid_renderer soft)
                fi
                if [[ "${system_capabilities[has_graphics]}" == "1" ]] ; then
                        log_msg 1 " Testing OpenGL 4 renderer..."
                        run_smoke_cmd "renderer_gl4" \
                                "Successfully loaded ref_gl4\.so as rendering backend\." \
                                "$dir_game_lib/quake2" "${smoke_base_args[@]}" \
                                +set vid_renderer gl4 +quit

                        log_msg 1 " Testing Vulkan renderer..."
                        run_smoke_cmd "renderer_vk" \
                                "Successfully loaded ref_vk\.so as rendering backend\." \
                                "$dir_game_lib/quake2" "${smoke_base_args[@]}" \
                                +set vid_renderer vk +quit
                else
                        log_msg 1 " Skipping hardware renderer tests (no DRI device detected)..."
                        smoketest_status[renderer_gl4]="SKIP"
                        smoketest_output[renderer_gl4]="Skipped (no hardware DRI device)"
                        smoketest_status[renderer_vk]="SKIP"
                        smoketest_output[renderer_vk]="Skipped (no hardware DRI device)"
                        smoketest_skipped=$((smoketest_skipped + 2))
                fi
		local expect_pat
		for mod in 3zb2 ctf jugfull rogue smd xatrix zaero ; do
			case "$mod" in
				3zb2)    expect_pat="Forcing deathmatch\\." ;;
				jugfull) expect_pat="Game is baseq2 built on" ;;
				smd)     expect_pat="Slight Mechanical Destruction" ;;
				*)       expect_pat="Game is ${mod} built on" ;;
			esac
			log_msg 1 " Testing mod: $mod..."
			log_msg 2 " Running smoke command: $dir_game_lib/quake2" \
				"${smoke_base_args[*]} ${smoke_vid_args[*]}" \
				"+set game $mod +map q2dm1 +quit"
			run_smoke_cmd "mod_$mod" "$expect_pat" \
				"$dir_game_lib/quake2" "${smoke_base_args[@]}" \
				"${smoke_vid_args[@]}" +set game "$mod" +map q2dm1 +quit
		done
                rm "${rm_v_opt[@]}" -rf "${user_home:?}/${smoke_cfgdir}"
        else
                log_msg 1 " No active graphical display detected; skipping renderer and mod startup tests..."
                for gui_test in renderer_gl4 renderer_vk mod_3zb2 mod_ctf mod_jugfull mod_rogue mod_smd mod_xatrix mod_zaero ; do
                        smoketest_status["$gui_test"]="SKIP"
                        smoketest_output["$gui_test"]="Skipped (no active display session)"
                        smoketest_skipped=$((smoketest_skipped + 1))
                done
        fi

        # RESTORE SABOTAGED FILES IF SABOTAGE TEST WAS ENABLED
        if [ "$sabotage" == "1" ] ; then
                log_msg 1 "\n SABOTAGE CLEANUP: restoring sabotaged files..."
                sudo mv "$dir_game_lib/zaero/game.so.sabotaged" "$dir_game_lib/zaero/game.so"
                sudo cp "${v_opt[@]}" "$builds/ref_vk/release/ref_vk.so" "$dir_game_lib/ref_vk.so"
        fi

        # PRINT SUMMARY TABLE (LEVEL 1+, OR LEVEL 0 IF ANY TEST FAILED)
        local summary_level=1
        if (( smoketest_failures > 0 )) ; then
                summary_level=0
        fi

        log_msg "$summary_level" "\n ================================================================================"
        log_msg "$summary_level" "   SMOKE TEST SUMMARY"
        log_msg "$summary_level" " ================================================================================\n"

        for test_name in "${smoketest_order[@]}" ; do
                if (( verbosity >= summary_level )) ; then
                        printf " [%-4s] %-46s : %s\n" "${smoketest_status[$test_name]}" "${smoketest_names[$test_name]}" "${smoketest_output[$test_name]}"
                fi
        done

        log_msg "$summary_level" ""
        if (( smoketest_skipped > 0 )) ; then
                log_msg "$summary_level" " NOTE: $smoketest_skipped test(s) skipped due to system display/graphics capabilities."
        fi

        if (( smoketest_failures > 0 )) ; then
                echo -e "\n ERROR: Smoke test completed with $smoketest_failures failure(s)!\n" >&2
                exit 1
        fi

        log_msg 1 "\n ALL APPLICABLE SMOKE TESTS PASSED!\n"

}



################################################################################
#  FINAL CLEAN UP


cleanup_temp_dirs() {
        # TAKE OUT THE TRASH
        if [ "$delete_builds" == "1" ] ;          then rm "${rm_v_opt[@]}" -rf "${builds:?}" ;          fi
        if [ "$delete_downloads" == "1" ] ;       then rm "${rm_v_opt[@]}" -rf "${downloads:?}" ;       fi
        if [ "$delete_game_data" == "1" ] ;       then rm "${rm_v_opt[@]}" -rf "${game_data:?}" ;       fi
        if [ "$delete_desktop_entries" == "1" ] ; then rm "${rm_v_opt[@]}" -rf "${desktop_staging:?}" ; fi
        if [ "$delete_user_mod_cfgs" == "1" ] ;   then rm "${rm_v_opt[@]}" -rf "${user_mod_cfgs:?}" ;   fi
}


################################################################################
#  UNINSTALL YAMAGI QUAKE II SUITE

uninstall_yamagi() {
        log_msg 1 "\n UNINSTALLING YAMAGI QUAKE II SUITE\n"

        # REMOVE SYSTEM BINARIES, LIBRARIES, AND GAME DATA
        if [[ -L "$bin_symlink" || -e "$bin_symlink" ]] ; then
                sudo rm "${rm_v_opt[@]}" -f "$bin_symlink"
        fi

        if [[ -d "$dir_game_lib" ]] ; then
                sudo rm "${rm_v_opt[@]}" -rf "$dir_game_lib"
        fi

        if [[ -d "$dir_game_share" ]] ; then
                sudo rm "${rm_v_opt[@]}" -rf "$dir_game_share"
        fi

        # REMOVE DESKTOP ENTRIES AND SVG ICONS
        sudo rm "${rm_v_opt[@]}" -f \
                "$system_icons"/quake2*.svg \
                "$system_desktop_entries"/quake2*.desktop

        refresh_desktop_caches


        # REMOVE SOURCE-BUILT SDL3 ARTIFACTS IN /usr/local IF PRESENT
        if [[ -d "$dir_local/include/SDL3" ]] || compgen -G "$dir_local/lib*/libSDL3*" >/dev/null 2>&1 ; then
                log_msg 1 " Removing source-built SDL3 files from $dir_local..."
                sudo rm "${rm_v_opt[@]}" -rf \
                        "$dir_local/include/SDL3" \
                        "$dir_local/lib/cmake/SDL3" \
                        "$dir_local/lib64/cmake/SDL3" \
                        "$dir_local/share/licenses/SDL3" \
                        "$dir_local/lib"/libSDL3* \
                        "$dir_local/lib64"/libSDL3* \
                        "$dir_local/lib/pkgconfig/sdl3.pc" \
                        "$dir_local/lib64/pkgconfig/sdl3.pc"
                run_quietly_if_silent sudo ldconfig
        fi

        # REMOVE LOCAL STAGING / DOWNLOADS IN assets/ (KEEPING REPO-TRACKED configs, docs, icons)
        local staging_dir
        for staging_dir in "$builds" "$downloads" "$game_data" "$desktop_staging" "$user_mod_cfgs" ; do
                if [[ -d "$staging_dir" ]] ; then
                        rm "${rm_v_opt[@]}" -rf "$staging_dir"
                fi
        done

        set +x 2>/dev/null || true
        cleanup_sudo

        cat <<-'_uninstall_msg_'

	 ================================================================================
	   UNINSTALLATION COMPLETE
	 ================================================================================

	   Coward! Quitting the Space Marines and running from the Strogg?!

	   All Yamagi Quake II system binaries, libraries, game data, desktop
	   launchers, icons, and downloaded/build staging files have been removed.
	   (System apt packages were left installed.)

	   Your personal saves, screenshots, and configuration files in:
	     ~/.yq2
	   were left completely intact in case you change your mind—or if you
	   wish to delete them manually.

	 ================================================================================

	_uninstall_msg_
}



################################################################################
#  MAIN ENTRY POINT


main() {
        setup_logging

        if (( uninstall_mode == 1 )) ; then
                uninstall_yamagi
                return 0
        fi
        log_msg 2 " CONFIG: verbosity=$verbosity,\
 run_system_checks=$run_system_checks,\
 run_smoketest=$run_smoketest,\
 delete_downloads=$delete_downloads,\
 delete_builds=$delete_builds,\
 delete_user_mod_cfgs=$delete_user_mod_cfgs"

        run_preflight_checks
        install_prerequisites
        log_toolchain_info
        prepare_directories
        backup_user_configs
        download_game_data
        prepare_game_data
        install_game_data
        build_sdl3
        build_and_install_yamagi
        install_user_configs
        install_desktop_entries
        normalize_permissions
        run_smoke_tests
        cleanup_temp_dirs

        # TURN OFF TRACE BEFORE FINAL SUMMARY IF LEVEL 3 WAS ACTIVE
        set +x 2>/dev/null || true

        # END THE sudo KEEPALIVE AND THEN PRINT EXIT MESSAGE
        cleanup_sudo

        # SHOW USER CONFIG CHANGES IF THERE WERE ANY
        if (( ${#config_install_notes[@]} > 0 )) ; then
                log_msg 1 "\n USER CONFIGURATION SUMMARY:"
                for note in "${config_install_notes[@]}" ; do
                        log_msg 1 "   * $note"
                done
        fi

        # CRY HAVOC! AND LET SLIP THE DOGS OF WAR!
        log_msg 1 "\n                              INSTALLATION COMPLETE!\n"
        log_msg 1 "                     CRY HAVOC! AND LET SLIP THE DOGS OF WAR!"

        if (( enable_logging == 1 )) ; then
                log_msg 1 "\n\n\n\n\n\n Plain-text log saved to: $log_file\n"
        else
                log_msg 1 ""
        fi
}



################################################################################
#  LOG TOOLCHAIN

log_toolchain_info()
{
  local gcc_ver
  if command -v gcc >/dev/null 2>&1; then
    gcc_ver="$(gcc --version | head -n 1 || true)"
  else
    gcc_ver="not installed"
  fi
  log_msg 1 "TOOLCHAIN: gcc=${gcc_ver}"
}


################################################################################
#  LOGGING AND VERBOSITY HELPERS


setup_logging() {
        local log_dir

        if (( verbosity == 0 )) ; then
                unzip_opt=(-q)
                git_opt=(--quiet)
                apt_opt=(-qq)
        elif (( verbosity == 1 )) ; then
                unzip_opt=(-q)
        fi

        if (( verbosity >= 2 )) ; then
                v_opt=(-v)
                unzip_opt=()
        fi

        if (( verbosity >= 3 )) ; then
                rm_v_opt=(-v)
                chmod_v_opt=(-v)
        fi

        if (( enable_logging == 1 )) ; then
                log_dir=$(dirname "$log_file")
                mkdir -p "$log_dir"
                : > "$log_file"

                cat > "$log_file" <<-_log_header_
		================================================================================
		 Yamagi Quake II Installer Log
		 Started : $(date '+%Y-%m-%d %H:%M:%S %Z')
		 Host    : $(hostname) ($(uname -srm))
		 User    : $USER
		 Verbose : $verbosity
		 Log File: $log_file
		================================================================================
		_log_header_

                # TEE ALL STDOUT AND STDERR TO PLAIN-TEXT LOG FILE
                exec > >(tee -a "$log_file") 2>&1
        fi

        if (( verbosity >= 3 )) ; then
                export PS4='+ [${LINENO}] '
                set -x
        fi

}


main "$@"
