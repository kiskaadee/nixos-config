#!/usr/bin/env bash
# 🖨️ Unified Epson Printer & Scanner CLI (SANE + CUPS)
# Provides timestamped scanning, CUPS print/queue management, and live device health checks.

set -euo pipefail

DEFAULT_SCAN_DIR="${PAPERCTL_SCAN_DIR:-$HOME/Pictures/Scans}"
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/paperctl"
SCANNER_CACHE_FILE="$CACHE_DIR/scanner-device"
QUIET=0
TMP_CLEANUP_DIR=""

cleanup_tmp() {
  if [[ -n "$TMP_CLEANUP_DIR" && -d "$TMP_CLEANUP_DIR" ]]; then
    rm -rf "$TMP_CLEANUP_DIR"
  fi
}

trap cleanup_tmp EXIT

log_info() {
  if [[ "$QUIET" -eq 0 ]]; then
    printf '%s\n' "$*" >&2
  fi
}

log_warn() {
  printf 'Warning: %s\n' "$*" >&2
}

log_err() {
  printf 'Error: %s\n' "$*" >&2
}

show_main_help() {
  cat << 'EOF'
Usage: paperctl <command> [OPTIONS]

Unified CLI for Epson scanning (SANE), printing (CUPS), and device health checks.

Commands:
  scan               Scan document(s) to PDF or image (default: 300 DPI color PDF)
  print              Print files or inspect/manage CUPS print queues
  status             Check scanner (SANE) and printer (CUPS + LAN IPP) reachability
                     Aliases: check, health

Environment Overrides:
  PAPERCTL_SCAN_DIR     Default scan output directory (default: ~/Pictures/Scans)
  PAPERCTL_SCAN_DEVICE  Explicit SANE scanner device URI (bypasses discovery/cache)
  PAPERCTL_PRINTER      Default CUPS printer queue name

Examples:
  paperctl scan
  paperctl scan -n contrato -m gray
  paperctl scan --multi -o ~/Documents/packet.pdf
  paperctl print --list
  paperctl print -n 2 --gray document.pdf
  paperctl status
EOF
}

show_scan_help() {
  cat << 'EOF'
Usage: paperctl scan [OPTIONS]

Scan page(s) from the Epson scanner (default: 300 DPI Color PDF to ~/Pictures/Scans).
Prints only the final saved file path to stdout; status messages go to stderr.

Options:
  -o, --output <path|dir>  Exact output file path or target directory
                           (default: $PAPERCTL_SCAN_DIR or ~/Pictures/Scans)
  -n, --name <prefix>      Filename prefix for timestamped output
                           (<prefix>-YYYYMMDD-HHMMSS.<ext>; default: scan)
  -f, --format <fmt>       Output format: pdf, png, jpeg (jpg), tiff (tif), pnm
                           (default: pdf, or inferred from -o extension)
  -r, --dpi <num>          Resolution in DPI (e.g. 75, 150, 300, 600, 1200; default: 300)
  -m, --mode <mode>        Color mode: color, gray, lineart (default: color)
  -M, --multi              Interactive multi-page flatbed scan merged into one PDF
  -d, --device <uri>       Explicit SANE device URI (skips cache & discovery)
      --refresh            Ignore cached scanner URI and re-discover
      --list               List all SANE devices and exit
      --force              Overwrite existing output file when using -o
  -q, --quiet              Suppress stderr status messages (stdout path still printed)
  -h, --help               Show this help message and exit

Examples:
  paperctl scan
  paperctl scan -n invoice -m gray -r 150
  paperctl scan --multi -n taxes
  paperctl scan -o ~/Documents/receipt.png
EOF
}

show_print_help() {
  cat << 'EOF'
Usage: paperctl print [OPTIONS] [FILE...]

Submit files to CUPS or inspect/cancel print queues.

Options:
      --list, --printers   Show CUPS default destination, printer queues, and URIs
      --queue, --jobs      Show active print jobs (optionally filtered by -P)
      --cancel <id|all>    Cancel a job ID or 'all' jobs (scoped to -P if given)
  -P, --printer <queue>    Target CUPS printer queue (default: $PAPERCTL_PRINTER or CUPS default)
  -n, --copies <N>         Number of copies (positive integer)
  -p, --pages <range>      Page range(s), e.g. 1-3,5
      --gray               Print in grayscale (ColorModel=Gray)
      --color              Print in color (ColorModel=RGB)
      --quality <lvl>      Print quality: normal or high
      --media <size>       Media size (e.g. Letter, A4, Legal, Oficio)
      --fit                Scale content to fit page (fit-to-page)
      --dry-run            Print the resolved lp command without submitting
  -h, --help               Show this help message and exit

Examples:
  paperctl print --list
  paperctl print --queue
  paperctl print --cancel all
  paperctl print -n 2 --gray --fit report.pdf
EOF
}

show_status_help() {
  cat << 'EOF'
Usage: paperctl status [OPTIONS]

Verify live Epson scanner (SANE) and printer (CUPS + LAN IPP) availability.

Options:
      --refresh            Force fresh SANE scanner discovery instead of using cache
  -P, --printer <queue>    Target CUPS printer queue (default: $PAPERCTL_PRINTER or CUPS default)
  -h, --help               Show this help message and exit
EOF
}

require_arg() {
  local flag="$1"
  local remaining="$2"
  if [[ "$remaining" -lt 2 ]]; then
    log_err "Option '$flag' requires an argument."
    return 1
  fi
}

probe_scanner_device() {
  local uri="$1"
  timeout 5 scanimage -d "$uri" -n >/dev/null 2>&1
}

discover_epson_scanner() {
  local devices
  local match=""
  devices="$(timeout 20 scanimage -f '%d%n' 2>/dev/null || true)"
  if [[ -z "$devices" ]]; then
    return 1
  fi

  match="$(printf '%s\n' "$devices" | grep -m 1 '^epsonds:' || true)"
  if [[ -z "$match" ]]; then
    match="$(printf '%s\n' "$devices" | grep -i -m 1 '^airscan:.*epson' || true)"
  fi
  if [[ -z "$match" ]]; then
    match="$(printf '%s\n' "$devices" | grep -i -m 1 'epson' || true)"
  fi

  if [[ -z "$match" ]]; then
    return 1
  fi

  printf '%s\n' "$match"
}

save_scanner_cache() {
  local uri="$1"
  mkdir -p "$CACHE_DIR"
  printf '%s\n' "$uri" > "$SCANNER_CACHE_FILE"
}

resolve_scanner_device() {
  local explicit_device="$1"
  local refresh="$2"
  local cached=""
  local discovered=""

  if [[ -n "$explicit_device" ]]; then
    printf '%s\n' "$explicit_device"
    return 0
  fi

  if [[ -n "${PAPERCTL_SCAN_DEVICE:-}" ]]; then
    printf '%s\n' "$PAPERCTL_SCAN_DEVICE"
    return 0
  fi

  if [[ "$refresh" -eq 0 && -r "$SCANNER_CACHE_FILE" ]]; then
    cached="$(head -n 1 "$SCANNER_CACHE_FILE" | tr -d '[:space:]')"
    if [[ -n "$cached" ]]; then
      if probe_scanner_device "$cached"; then
        printf '%s\n' "$cached"
        return 0
      fi
      log_info "Cached scanner '$cached' unreachable; re-discovering..."
    fi
  fi

  log_info "Discovering Epson scanner..."
  discovered="$(discover_epson_scanner || true)"
  if [[ -n "$discovered" ]]; then
    save_scanner_cache "$discovered"
    printf '%s\n' "$discovered"
    return 0
  fi

  log_err "No Epson scanner found. Check power/Wi-Fi or run 'paperctl scan --list'."
  return 1
}

normalize_format() {
  local raw="$1"
  local lower
  lower="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    pdf|png|pnm)
      printf '%s\n' "$lower"
      ;;
    jpg|jpeg)
      printf 'jpeg\n'
      ;;
    tif|tiff)
      printf 'tiff\n'
      ;;
    *)
      return 1
      ;;
  esac
}

normalize_mode() {
  local raw="$1"
  local lower
  lower="$(printf '%s' "$raw" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    color)
      printf 'Color\n'
      ;;
    gray|grey)
      printf 'Gray\n'
      ;;
    lineart)
      printf 'Lineart\n'
      ;;
    *)
      return 1
      ;;
  esac
}

format_to_ext() {
  case "$1" in
    jpeg) printf 'jpg\n' ;;
    tiff) printf 'tiff\n' ;;
    *) printf '%s\n' "$1" ;;
  esac
}

cmd_scan() {
  local format="pdf"
  local dpi="300"
  local mode="color"
  local name_prefix="scan"
  local output_arg=""
  local device_arg=""
  local refresh=0
  local list_only=0
  local multi=0
  local force=0
  local format_explicit=0

  while [[ $# -gt 0 ]]; do
    case "$1" in
      -o|--output)
        require_arg "$1" "$#"
        output_arg="$2"
        shift 2
        ;;
      -n|--name)
        require_arg "$1" "$#"
        name_prefix="$2"
        shift 2
        ;;
      -f|--format)
        require_arg "$1" "$#"
        if ! format="$(normalize_format "$2")"; then
          log_err "Unsupported format '$2'. Expected: pdf, png, jpeg, tiff, pnm."
          return 1
        fi
        format_explicit=1
        shift 2
        ;;
      -r|--dpi)
        require_arg "$1" "$#"
        dpi="$2"
        shift 2
        ;;
      -m|--mode)
        require_arg "$1" "$#"
        mode="$2"
        shift 2
        ;;
      -M|--multi)
        multi=1
        shift
        ;;
      -d|--device)
        require_arg "$1" "$#"
        device_arg="$2"
        shift 2
        ;;
      --refresh)
        refresh=1
        shift
        ;;
      --list)
        list_only=1
        shift
        ;;
      --force)
        force=1
        shift
        ;;
      -q|--quiet)
        QUIET=1
        shift
        ;;
      -h|--help)
        show_scan_help
        return 0
        ;;
      -*)
        log_err "Unknown option for scan: $1"
        show_scan_help >&2
        return 1
        ;;
      *)
        log_err "Unexpected argument '$1'. Use -o/--output for a file/directory or -n/--name for a timestamped prefix."
        return 1
        ;;
    esac
  done

  if [[ "$list_only" -eq 1 ]]; then
    scanimage -L
    return 0
  fi

  if [[ ! "$dpi" =~ ^[0-9]+$ ]] || [[ "$dpi" -le 0 ]]; then
    log_err "Invalid DPI '$dpi'. Expected a positive integer (e.g. 150, 300, 600)."
    return 1
  fi

  local sane_mode
  if ! sane_mode="$(normalize_mode "$mode")"; then
    log_err "Unsupported mode '$mode'. Expected: color, gray, lineart."
    return 1
  fi

  if [[ -z "$name_prefix" || "$name_prefix" == */* ]]; then
    log_err "Invalid --name prefix '$name_prefix' (must be non-empty and not contain '/')."
    return 1
  fi

  local timestamp
  timestamp="$(date +%Y%m%d-%H%M%S)"
  local dest_path=""
  local ext=""

  if [[ -z "$output_arg" ]]; then
    ext="$(format_to_ext "$format")"
    dest_path="$DEFAULT_SCAN_DIR/${name_prefix}-${timestamp}.${ext}"
  elif [[ -d "$output_arg" || "$output_arg" == */ ]]; then
    local clean_dir="${output_arg%/}"
    if [[ -z "$clean_dir" ]]; then
      clean_dir="/"
    fi
    ext="$(format_to_ext "$format")"
    dest_path="${clean_dir}/${name_prefix}-${timestamp}.${ext}"
  else
    if [[ "$format_explicit" -eq 0 ]]; then
      local base_name="${output_arg##*/}"
      if [[ "$base_name" == *.* ]]; then
        local ext_part="${base_name##*.}"
        local inferred=""
        if inferred="$(normalize_format "$ext_part" 2>/dev/null)"; then
          format="$inferred"
        fi
      fi
    fi
    dest_path="$output_arg"
  fi

  if [[ "$multi" -eq 1 && "$format" != "pdf" ]]; then
    log_err "--multi only supports PDF output (got format '$format')."
    return 1
  fi

  if [[ -e "$dest_path" && "$force" -eq 0 ]]; then
    log_err "Output file already exists: '$dest_path'. Pass --force to overwrite."
    return 1
  fi

  local device
  device="$(resolve_scanner_device "$device_arg" "$refresh")"

  local dest_dir
  dest_dir="$(dirname "$dest_path")"
  mkdir -p "$dest_dir"

  TMP_CLEANUP_DIR="$(mktemp -d)"

  # Bypass scanimage --format=pdf: upstream sane-backends hardcodes SANE_PDF_IMAGE_COLOR
  # (/DeviceRGB) even for 1-channel Gray/Lineart frames, corrupting monochrome PDFs.
  local scan_format="$format"
  if [[ "$format" == "pdf" ]]; then
    if [[ "$sane_mode" == "Color" ]]; then
      scan_format="jpeg"
    else
      scan_format="png"
    fi
  fi

  local scan_ext
  scan_ext="$(format_to_ext "$scan_format")"

  local -a base_cmd=(
    scanimage
    -d "$device"
    "--format=$scan_format"
    "--resolution=$dpi"
    "--mode=$sane_mode"
  )
  if [[ "$QUIET" -eq 0 ]]; then
    base_cmd+=(-p)
  fi

  if [[ "$multi" -eq 0 ]]; then
    local tmp_scan="$TMP_CLEANUP_DIR/scan.${scan_ext}"
    log_info "Scanning ($dpi DPI, $sane_mode, $format) from $device..."
    "${base_cmd[@]}" -o "$tmp_scan"
    if [[ "$format" == "pdf" ]]; then
      local tmp_pdf="$TMP_CLEANUP_DIR/scan.pdf"
      img2pdf -o "$tmp_pdf" "$tmp_scan"
      mv -f "$tmp_pdf" "$dest_path"
    else
      mv -f "$tmp_scan" "$dest_path"
    fi
  else
    local -a pages=()
    local page_num=1
    local reply=""

    while true; do
      local page_file
      page_file="$(printf '%s/page-%03d.%s' "$TMP_CLEANUP_DIR" "$page_num" "$scan_ext")"
      log_info "Scanning page $page_num ($dpi DPI, $sane_mode, pdf) from $device..."
      "${base_cmd[@]}" -o "$page_file"
      pages+=("$page_file")

      printf "Page %d scanned. Place next page and press Enter (or 'q' + Enter to finish): " "$page_num" >&2
      if [[ -r /dev/tty ]]; then
        if ! IFS= read -r reply < /dev/tty; then
          break
        fi
      else
        if ! IFS= read -r reply; then
          break
        fi
      fi

      case "$reply" in
        q|Q|quit|QUIT)
          break
          ;;
      esac
      page_num=$((page_num + 1))
    done

    local merged_file="$TMP_CLEANUP_DIR/merged.pdf"
    if [[ "${#pages[@]}" -eq 1 ]]; then
      log_info "Building PDF..."
    else
      log_info "Merging ${#pages[@]} pages into PDF..."
    fi
    img2pdf -o "$merged_file" "${pages[@]}"
    mv -f "$merged_file" "$dest_path"
  fi

  log_info "Saved: $dest_path"
  printf '%s\n' "$dest_path"
}

check_cups_scheduler() {
  if ! lpstat -r >/dev/null 2>&1; then
    log_err "CUPS scheduler is not running or unreachable."
    return 1
  fi
}

resolve_cups_printer() {
  local explicit_printer="$1"
  if [[ -n "$explicit_printer" ]]; then
    printf '%s\n' "$explicit_printer"
    return 0
  fi

  if [[ -n "${PAPERCTL_PRINTER:-}" ]]; then
    printf '%s\n' "$PAPERCTL_PRINTER"
    return 0
  fi

  local default_line=""
  default_line="$(lpstat -d 2>/dev/null || true)"
  if [[ "$default_line" =~ :\ ([^[:space:]]+)$ ]]; then
    printf '%s\n' "${BASH_REMATCH[1]}"
    return 0
  fi

  return 1
}

cmd_print() {
  local action="print"
  local printer="${PAPERCTL_PRINTER:-}"
  local copies=""
  local page_range=""
  local color_mode=""
  local quality=""
  local media=""
  local fit=0
  local dry_run=0
  local cancel_target=""
  local -a files=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --list|--printers)
        if [[ "$action" != "print" && "$action" != "list" ]]; then
          log_err "Cannot combine --list with --$action."
          return 1
        fi
        action="list"
        shift
        ;;
      --queue|--jobs)
        if [[ "$action" != "print" && "$action" != "queue" ]]; then
          log_err "Cannot combine --queue with --$action."
          return 1
        fi
        action="queue"
        shift
        ;;
      --cancel)
        require_arg "$1" "$#"
        if [[ "$action" != "print" && "$action" != "cancel" ]]; then
          log_err "Cannot combine --cancel with --$action."
          return 1
        fi
        action="cancel"
        cancel_target="$2"
        shift 2
        ;;
      -P|--printer)
        require_arg "$1" "$#"
        printer="$2"
        shift 2
        ;;
      -n|--copies)
        require_arg "$1" "$#"
        copies="$2"
        shift 2
        ;;
      -p|--pages)
        require_arg "$1" "$#"
        page_range="$2"
        shift 2
        ;;
      --gray)
        if [[ "$color_mode" == "RGB" ]]; then
          log_err "Cannot combine --gray and --color."
          return 1
        fi
        color_mode="Gray"
        shift
        ;;
      --color)
        if [[ "$color_mode" == "Gray" ]]; then
          log_err "Cannot combine --gray and --color."
          return 1
        fi
        color_mode="RGB"
        shift
        ;;
      --quality)
        require_arg "$1" "$#"
        local q_lower
        q_lower="$(printf '%s' "$2" | tr '[:upper:]' '[:lower:]')"
        case "$q_lower" in
          normal) quality="Normal" ;;
          high) quality="High" ;;
          *)
            log_err "Invalid --quality '$2'. Expected: normal or high."
            return 1
            ;;
        esac
        shift 2
        ;;
      --media)
        require_arg "$1" "$#"
        media="$2"
        shift 2
        ;;
      --fit)
        fit=1
        shift
        ;;
      --dry-run)
        dry_run=1
        shift
        ;;
      -h|--help)
        show_print_help
        return 0
        ;;
      --)
        shift
        while [[ $# -gt 0 ]]; do
          files+=("$1")
          shift
        done
        ;;
      -*)
        log_err "Unknown option for print: $1"
        show_print_help >&2
        return 1
        ;;
      *)
        files+=("$1")
        shift
        ;;
    esac
  done

  check_cups_scheduler

  case "$action" in
    list)
      if [[ "${#files[@]}" -gt 0 ]]; then
        log_err "Unexpected file argument(s) with --list."
        return 1
      fi
      lpstat -d 2>/dev/null || true
      echo "---"
      lpstat -p 2>/dev/null || true
      echo "---"
      lpstat -v 2>/dev/null || true
      return 0
      ;;
    queue)
      if [[ "${#files[@]}" -gt 0 ]]; then
        log_err "Unexpected file argument(s) with --queue."
        return 1
      fi
      local jobs=""
      if [[ -n "$printer" ]]; then
        jobs="$(lpstat -o "$printer" 2>/dev/null || true)"
      else
        jobs="$(lpstat -o 2>/dev/null || true)"
      fi
      if [[ -z "$jobs" ]]; then
        echo "No active print jobs."
      else
        printf '%s\n' "$jobs"
      fi
      return 0
      ;;
    cancel)
      if [[ "${#files[@]}" -gt 0 ]]; then
        log_err "Unexpected file argument(s) with --cancel."
        return 1
      fi
      if [[ "$cancel_target" == "all" ]]; then
        if [[ -n "$printer" ]]; then
          cancel -a "$printer"
        else
          cancel -a
        fi
      else
        cancel "$cancel_target"
      fi
      return 0
      ;;
  esac

  if [[ "${#files[@]}" -eq 0 ]]; then
    log_err "No files provided to print. Pass file(s), or use --list / --queue."
    return 1
  fi

  if [[ -n "$copies" ]]; then
    if [[ ! "$copies" =~ ^[0-9]+$ ]] || [[ "$copies" -le 0 ]]; then
      log_err "Invalid --copies '$copies'. Expected a positive integer."
      return 1
    fi
  fi

  local f
  for f in "${files[@]}"; do
    if [[ ! -f "$f" || ! -r "$f" ]]; then
      log_err "File not found or unreadable: '$f'"
      return 1
    fi
  done

  local -a cmd=(lp)
  if [[ -n "$printer" ]]; then
    cmd+=(-d "$printer")
  fi
  if [[ -n "$copies" ]]; then
    cmd+=(-n "$copies")
  fi
  if [[ -n "$page_range" ]]; then
    cmd+=(-P "$page_range")
  fi
  if [[ -n "$color_mode" ]]; then
    cmd+=(-o "ColorModel=$color_mode")
  fi
  if [[ -n "$quality" ]]; then
    cmd+=(-o "cupsPrintQuality=$quality")
  fi
  if [[ -n "$media" ]]; then
    cmd+=(-o "media=$media")
  fi
  if [[ "$fit" -eq 1 ]]; then
    cmd+=(-o "fit-to-page")
  fi
  cmd+=("${files[@]}")

  if [[ "$dry_run" -eq 1 ]]; then
    printf '%q ' "${cmd[@]}"
    printf '\n'
    return 0
  fi

  "${cmd[@]}"
}

cmd_status() {
  local refresh=0
  local printer_arg=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --refresh)
        refresh=1
        shift
        ;;
      -P|--printer)
        require_arg "$1" "$#"
        printer_arg="$2"
        shift 2
        ;;
      -h|--help)
        show_status_help
        return 0
        ;;
      *)
        log_err "Unknown option for status: $1"
        show_status_help >&2
        return 1
        ;;
    esac
  done

  local scanner_ok=0
  local printer_ok=0

  # 1. Scanner (SANE)
  if [[ -n "${PAPERCTL_SCAN_DEVICE:-}" ]]; then
    if probe_scanner_device "$PAPERCTL_SCAN_DEVICE"; then
      printf '[OK]   Scanner (SANE): %s (PAPERCTL_SCAN_DEVICE)\n' "$PAPERCTL_SCAN_DEVICE"
      scanner_ok=1
    else
      printf '[FAIL] Scanner (SANE): %s unreachable\n' "$PAPERCTL_SCAN_DEVICE"
    fi
  else
    local used_cache=0
    if [[ "$refresh" -eq 0 && -r "$SCANNER_CACHE_FILE" ]]; then
      local cached=""
      cached="$(head -n 1 "$SCANNER_CACHE_FILE" | tr -d '[:space:]')"
      if [[ -n "$cached" ]] && probe_scanner_device "$cached"; then
        printf '[OK]   Scanner (SANE): %s (cached)\n' "$cached"
        scanner_ok=1
        used_cache=1
      fi
    fi

    if [[ "$used_cache" -eq 0 ]]; then
      local discovered=""
      discovered="$(discover_epson_scanner || true)"
      if [[ -n "$discovered" ]] && probe_scanner_device "$discovered"; then
        save_scanner_cache "$discovered"
        printf '[OK]   Scanner (SANE): %s (discovered)\n' "$discovered"
        scanner_ok=1
      else
        printf '[FAIL] Scanner (SANE): no reachable Epson scanner found (check power/Wi-Fi)\n'
      fi
    fi
  fi

  # 2. Printer (CUPS + LAN IPP)
  if ! lpstat -r >/dev/null 2>&1; then
    printf '[FAIL] Printer (CUPS): scheduler is not running\n'
  else
    local queue=""
    queue="$(resolve_cups_printer "$printer_arg" || true)"
    if [[ -z "$queue" ]]; then
      printf '[FAIL] Printer (CUPS): no printer queue configured or selected\n'
    else
      local p_status=""
      p_status="$(lpstat -p "$queue" 2>/dev/null | head -n 1 || true)"
      if [[ -z "$p_status" ]]; then
        printf '[FAIL] Printer (CUPS): queue "%s" not found\n' "$queue"
      else
        printf '[OK]   Printer (CUPS): %s\n' "$p_status"

        local v_line=""
        v_line="$(lpstat -v "$queue" 2>/dev/null | head -n 1 || true)"
        local uri=""
        if [[ "$v_line" =~ :\ ([^[:space:]]+)$ ]]; then
          uri="${BASH_REMATCH[1]}"
          printf '       Device URI: %s\n' "$uri"
        fi

        if [[ "$uri" =~ ^(ipp|ipps|http|https|socket)://([^/:]+)(:([0-9]+))? ]]; then
          local scheme="${BASH_REMATCH[1]}"
          local host="${BASH_REMATCH[2]}"
          local port="${BASH_REMATCH[4]}"
          if [[ -z "$port" ]]; then
            case "$scheme" in
              socket) port=9100 ;;
              *) port=631 ;;
            esac
          fi

          # shellcheck disable=SC2016
          if timeout 2 bash -c 'exec 3<>/dev/tcp/"$1"/"$2" && exec 3>&-' _ "$host" "$port" 2>/dev/null; then
            printf '[OK]   Printer LAN: %s:%s reachable\n' "$host" "$port"
            printer_ok=1
          else
            printf '[FAIL] Printer LAN: %s:%s unreachable (check power/Wi-Fi)\n' "$host" "$port"
          fi
        else
          # Non-TCP URI (e.g. implicitclass:// or usb://) — rely on CUPS queue existence
          printer_ok=1
        fi

        local jobs=""
        jobs="$(lpstat -o "$queue" 2>/dev/null || true)"
        if [[ -z "$jobs" ]]; then
          printf '       Active jobs: 0\n'
        else
          local job_count
          job_count="$(printf '%s\n' "$jobs" | wc -l | tr -d '[:space:]')"
          printf '       Active jobs: %s\n' "$job_count"
        fi
      fi
    fi
  fi

  if [[ "$scanner_ok" -eq 1 && "$printer_ok" -eq 1 ]]; then
    return 0
  fi
  return 1
}

main() {
  if [[ $# -eq 0 ]]; then
    show_main_help
    return 0
  fi

  local subcmd="$1"
  shift

  case "$subcmd" in
    scan)
      cmd_scan "$@"
      ;;
    print)
      cmd_print "$@"
      ;;
    status|check|health)
      cmd_status "$@"
      ;;
    -h|--help|help)
      show_main_help
      ;;
    *)
      log_err "Unknown command: '$subcmd'"
      show_main_help >&2
      return 1
      ;;
  esac
}

main "$@"
