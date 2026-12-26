#!/usr/bin/env bash
# Export a standalone Windows x86_64 build of Mind Freak and package it as a .zip.
#
# Generates a temporary gitignored export_presets.cfg in the repository root,
# runs Godot 4.7.2 headless export, verifies the output artifacts, and removes
# the temporary preset file on exit.
#
# Usage:
#   tools/export_windows.sh [options]
#
# Options:
#   --out <dir>        Output directory for exported files
#                      (default: <repo>/.runtime/export/MindFreak_Win64)
#   --zip <path>       Output .zip archive path (default: <out>.zip)
#   --no-zip           Skip creating the .zip archive
#   --release          Export release build (default)
#   --debug            Export debug build
#   --embed-pck        Embed the .pck inside the .exe (default: separate .pck)
#   --godot <path>     Godot executable (default: $GODOT, godot on PATH, or ~/.local/bin/godot)
#   --skip-import      Skip pre-export --headless --import when .godot/ is already warm
#   --no-clean         Do not remove existing files inside --out before export
#   --keep-presets     Keep generated export_presets.cfg after export
#   --force-presets    Overwrite an existing export_presets.cfg (refused by default)
#   -h, --help         Show this help message
#
# Environment overrides:
#   GODOT              Godot executable path
#   EXPORT_OUT_DIR     Default output directory (overridden by --out)
#   EXPORT_ZIP_PATH    Default .zip path (overridden by --zip)

set -euo pipefail

APP_NAME="Mind Freak"
PRESET_NAME="Windows Desktop"
DEFAULT_VERSION="0.1.0.0"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
[ -f "$ROOT/project.godot" ] || { echo "error: project.godot not found at $ROOT" >&2; exit 1; }

OUT_DIR="${EXPORT_OUT_DIR:-$ROOT/.runtime/export/MindFreak_Win64}"
ZIP_PATH="${EXPORT_ZIP_PATH:-}"
MAKE_ZIP=1
BUILD_MODE="release"
EMBED_PCK="false"
GODOT_BIN="${GODOT:-}"
SKIP_IMPORT=0
CLEAN_OUT=1
KEEP_PRESETS=0
FORCE_PRESETS=0

usage() {
	sed -n '2,29p' "$0" | sed 's/^# \{0,1\}//'
}

die() {
	echo "error: $*" >&2
	exit 1
}

while [ $# -gt 0 ]; do
	case "$1" in
		--out)
			[ $# -ge 2 ] || die "--out requires a directory argument"
			[ -n "$2" ] || die "--out must not be empty"
			OUT_DIR="$2"
			shift 2
			;;
		--out=*)
			OUT_DIR="${1#--out=}"
			[ -n "$OUT_DIR" ] || die "--out must not be empty"
			shift
			;;
		--zip)
			[ $# -ge 2 ] || die "--zip requires a file path argument"
			[ -n "$2" ] || die "--zip must not be empty"
			ZIP_PATH="$2"
			shift 2
			;;
		--zip=*)
			ZIP_PATH="${1#--zip=}"
			[ -n "$ZIP_PATH" ] || die "--zip must not be empty"
			shift
			;;
		--no-zip)
			MAKE_ZIP=0
			shift
			;;
		--release)
			BUILD_MODE="release"
			shift
			;;
		--debug)
			BUILD_MODE="debug"
			shift
			;;
		--embed-pck)
			EMBED_PCK="true"
			shift
			;;
		--godot)
			[ $# -ge 2 ] || die "--godot requires a path argument"
			[ -n "$2" ] || die "--godot must not be empty"
			GODOT_BIN="$2"
			shift 2
			;;
		--godot=*)
			GODOT_BIN="${1#--godot=}"
			[ -n "$GODOT_BIN" ] || die "--godot must not be empty"
			shift
			;;
		--skip-import)
			SKIP_IMPORT=1
			shift
			;;
		--no-clean)
			CLEAN_OUT=0
			shift
			;;
		--keep-presets)
			KEEP_PRESETS=1
			shift
			;;
		--force-presets)
			FORCE_PRESETS=1
			shift
			;;
		-h|--help)
			usage
			exit 0
			;;
		*)
			die "unknown option: $1 (use --help)"
			;;
	esac
done

command -v python3 > /dev/null 2>&1 || die "python3 is required"

normalize_path() {
	local p="$1"
	if [[ "$p" =~ ^[A-Za-z]:[/\\] ]]; then
		command -v wslpath > /dev/null 2>&1 || die "wslpath is required to convert Windows path: $p"
		p="$(wslpath -u "$p")"
	fi
	python3 -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$p"
}

[ -n "$OUT_DIR" ] || die "--out must not be empty"
ROOT_REAL="$(normalize_path "$ROOT")"
HOME_REAL="$(normalize_path "$HOME")"
OUT_DIR="$(normalize_path "$OUT_DIR")"
[ "$OUT_DIR" != "/" ] || die "refusing to export directly into /"
OUT_DIR="${OUT_DIR%/}"
if [[ "${ROOT_REAL}/" == "${OUT_DIR}/"* ]]; then
	die "refusing to export into repository or its ancestor: $OUT_DIR"
fi
if [[ "${HOME_REAL}/" == "${OUT_DIR}/"* ]]; then
	die "refusing to export into HOME or its ancestor: $OUT_DIR"
fi
if [[ "$OUT_DIR" == "${ROOT_REAL}/"* && "$OUT_DIR" != "${ROOT_REAL}/.runtime/"* ]]; then
	die "refusing to export inside repository outside .runtime/: $OUT_DIR"
fi

if [ -z "$ZIP_PATH" ]; then
	ZIP_PATH="${OUT_DIR}.zip"
else
	ZIP_PATH="$(normalize_path "$ZIP_PATH")"
fi
if [ "$MAKE_ZIP" = 1 ]; then
	case "$ZIP_PATH" in
		"$OUT_DIR"|"$OUT_DIR"/*)
			die "--zip ($ZIP_PATH) must not be inside --out ($OUT_DIR)"
			;;
	esac
	if [[ "$ZIP_PATH" == "${ROOT_REAL}/"* && "$ZIP_PATH" != "${ROOT_REAL}/.runtime/"* ]]; then
		die "refusing to write zip inside repository outside .runtime/: $ZIP_PATH"
	fi
fi

resolve_godot() {
	if [ -n "$GODOT_BIN" ]; then
		if [[ "$GODOT_BIN" != */* && "$GODOT_BIN" != *\\* ]] && command -v "$GODOT_BIN" > /dev/null 2>&1; then
			GODOT_BIN="$(command -v "$GODOT_BIN")"
		else
			GODOT_BIN="$(normalize_path "$GODOT_BIN")"
		fi
		[ -x "$GODOT_BIN" ] || [ -f "$GODOT_BIN" ] || die "Godot binary not found: $GODOT_BIN"
		return 0
	fi
	if command -v godot > /dev/null 2>&1; then
		GODOT_BIN="$(command -v godot)"
		return 0
	fi
	if [ -x "${HOME}/.local/bin/godot" ]; then
		GODOT_BIN="${HOME}/.local/bin/godot"
		return 0
	fi
	die "Godot executable not found. Pass --godot <path> or set GODOT."
}

resolve_godot

IS_WIN_GODOT=0
if [[ "$GODOT_BIN" == *.exe ]]; then
	IS_WIN_GODOT=1
fi

GODOT_RAW_VERSION="$("$GODOT_BIN" --version < /dev/null 2>/dev/null | tr -d '\r' | head -n 1)"
[ -n "$GODOT_RAW_VERSION" ] || die "failed to query Godot version from $GODOT_BIN"
TEMPLATE_VERSION="$(printf '%s\n' "$GODOT_RAW_VERSION" | sed -E 's/\.(official|mono|custom_build)\..*$//')"
TEMPLATE_FILE="windows_${BUILD_MODE}_x86_64.exe"

if [ "$IS_WIN_GODOT" = 0 ]; then
	XDG_DATA_DIR="${XDG_DATA_HOME:-${HOME}/.local/share}"
	TEMPLATE_DIR="${XDG_DATA_DIR}/godot/export_templates/${TEMPLATE_VERSION}"
	if [ ! -f "${TEMPLATE_DIR}/${TEMPLATE_FILE}" ]; then
		die "missing export template: ${TEMPLATE_DIR}/${TEMPLATE_FILE}. Install Godot_v${TEMPLATE_VERSION%.*}-${TEMPLATE_VERSION##*.}_export_templates.tpz into ${TEMPLATE_DIR}."
	fi
fi

PRESETS_FILE="$ROOT/export_presets.cfg"
CREATED_PRESETS=0

if [ -e "$PRESETS_FILE" ] && [ "$FORCE_PRESETS" = 0 ]; then
	die "refusing to overwrite existing $PRESETS_FILE (remove it or pass --force-presets)"
fi

cleanup() {
	if [ "$CREATED_PRESETS" = 1 ] && [ "$KEEP_PRESETS" = 0 ]; then
		rm -f "$PRESETS_FILE"
	fi
}
trap cleanup EXIT

if [ "$CLEAN_OUT" = 1 ] && [ -d "$OUT_DIR" ]; then
	rm -rf "$OUT_DIR"
fi
mkdir -p "$OUT_DIR"

EXE_PATH_UNIX="${OUT_DIR}/${APP_NAME}.exe"
if [ "$IS_WIN_GODOT" = 1 ]; then
	command -v wslpath > /dev/null 2>&1 || die "wslpath is required when using a Windows Godot executable"
	EXPORT_PATH_CFG="$(wslpath -m "$EXE_PATH_UNIX")"
	GODOT_PROJECT_ARG="$(wslpath -w "$ROOT")"
else
	EXPORT_PATH_CFG="$EXE_PATH_UNIX"
	GODOT_PROJECT_ARG="$ROOT"
fi

# Exclude non-runtime directories and authoring/dev files.
# Note: fixtures/ is intentionally kept because autoload/run_state.gd references RunFixture.
EXCLUDE_FILTER="art_source/*,third_party_sources/*,tests/*,tools/*,docs/*,verification/*,artifacts/*,prototypes/*,.audit/*,.specs/*,.github/*,.cursor/*,.qoder/*,.runtime/*,.local-user/*,*.md,*.cmd,*.sh,*.py,*.blend,*.blend1,*.ps1,*.bat,*.tmp,*.log,*.zip"

cat > "$PRESETS_FILE" <<EOF
[preset.0]

name="${PRESET_NAME}"
platform="Windows Desktop"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter="${EXCLUDE_FILTER}"
export_path="${EXPORT_PATH_CFG}"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=0
binary_format/embed_pck=${EMBED_PCK}
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
shader_baker/enabled=false
binary_format/architecture="x86_64"
codesign/enable=false
application/modify_resources=true
application/icon="res://icon.ico"
application/console_wrapper_icon=""
application/icon_interpolation=4
application/file_version="${DEFAULT_VERSION}"
application/product_version="${DEFAULT_VERSION}"
application/company_name="${APP_NAME}"
application/product_name="${APP_NAME}"
application/file_description="${APP_NAME}"
application/copyright=""
application/trademarks=""
application/export_angle=0
application/export_d3d12=0
application/d3d12_agility_sdk_multiarch=true
ssh_remote_deploy/enabled=false
EOF
CREATED_PRESETS=1

LOG_DIR="$ROOT/.runtime/export_logs"
mkdir -p "$LOG_DIR"
IMPORT_LOG="$LOG_DIR/import.log"
EXPORT_LOG="$LOG_DIR/export_windows_${BUILD_MODE}.log"

has_godot_errors() {
	grep -E '^(SCRIPT )?ERROR|^USER ERROR|Parse Error|Failed loading resource:|Failed to load script|Error importing|Failed to instantiate an autoload|ERROR:.*export|Failed to export|Cannot export' "$1" \
		| grep -vE 'resources still in use at exit|ObjectDB instances leaked at exit|RID allocations .* leaked at exit'
}

if [ "$SKIP_IMPORT" = 0 ] || [ ! -f "$ROOT/.godot/global_script_class_cache.cfg" ]; then
	echo "== importing project resources (${GODOT_RAW_VERSION})"
	"$GODOT_BIN" --headless --path "$GODOT_PROJECT_ARG" --import < /dev/null > "$IMPORT_LOG" 2>&1 || {
		echo "FAIL  import failed; tail of $IMPORT_LOG:" >&2
		tail -n 30 "$IMPORT_LOG" >&2
		exit 1
	}
	import_errs="$(has_godot_errors "$IMPORT_LOG" || true)"
	if [ -n "$import_errs" ]; then
		echo "FAIL  import log reported errors ($IMPORT_LOG):" >&2
		printf '%s\n' "$import_errs" | sed -n '1,20p' >&2
		exit 1
	fi
	echo "ok    import finished ($IMPORT_LOG)"
fi

EXPORT_FLAG="--export-release"
[ "$BUILD_MODE" = "debug" ] && EXPORT_FLAG="--export-debug"

echo "== exporting Windows Desktop (${BUILD_MODE}, embed_pck=${EMBED_PCK}) -> ${EXE_PATH_UNIX}"
"$GODOT_BIN" --headless --path "$GODOT_PROJECT_ARG" "$EXPORT_FLAG" "$PRESET_NAME" "$EXPORT_PATH_CFG" < /dev/null > "$EXPORT_LOG" 2>&1 || {
	echo "FAIL  export failed; tail of $EXPORT_LOG:" >&2
	tail -n 40 "$EXPORT_LOG" >&2
	exit 1
}

export_errs="$(has_godot_errors "$EXPORT_LOG" || true)"
if [ -n "$export_errs" ]; then
	echo "FAIL  export log reported errors ($EXPORT_LOG):" >&2
	printf '%s\n' "$export_errs" | sed -n '1,20p' >&2
	exit 1
fi

[ -s "$EXE_PATH_UNIX" ] || die "expected executable not created: $EXE_PATH_UNIX"
if [ "$EMBED_PCK" = "false" ]; then
	[ -s "${OUT_DIR}/${APP_NAME}.pck" ] || die "expected pck not created: ${OUT_DIR}/${APP_NAME}.pck"
fi

echo "ok    export succeeded ($EXPORT_LOG)"
ls -lh "$OUT_DIR"

if [ "$MAKE_ZIP" = 1 ]; then
	mkdir -p "$(dirname "$ZIP_PATH")"
	rm -f "$ZIP_PATH"
	ARCHIVE_ROOT="$(basename "$OUT_DIR")"
	echo "== packaging archive -> ${ZIP_PATH} (root: ${ARCHIVE_ROOT}/)"
	python3 - "$OUT_DIR" "$ZIP_PATH" "$ARCHIVE_ROOT" <<'PY'
import os
import sys
import zipfile

out_dir, zip_path, root_name = sys.argv[1], sys.argv[2], sys.argv[3]
with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as zf:
    for dirpath, dirnames, filenames in os.walk(out_dir):
        dirnames.sort()
        for fname in sorted(filenames):
            full = os.path.join(dirpath, fname)
            rel = os.path.relpath(full, out_dir)
            arcname = os.path.join(root_name, rel).replace(os.sep, "/")
            zf.write(full, arcname)
PY
	[ -s "$ZIP_PATH" ] || die "zip archive was not created: $ZIP_PATH"
	echo "ok    archive created:"
	ls -lh "$ZIP_PATH"
	sha256sum "$ZIP_PATH"
fi
