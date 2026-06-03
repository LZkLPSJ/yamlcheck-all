# shellcheck shell=bash
# Shared helpers for the yamlcheck command line tool.

YC_VERSION="0.4.0"
YC_MAX_LINE=200
YC_STRICT=0
YC_QUIET=0
YC_IGNORE_DIRS=(".git" "node_modules" "vendor" "dist")

yc_usage() {
  cat <<'EOF'
usage: yamlcheck [options] [path ...]

options:
  -c, --config FILE   read settings from a TOML file
  -q, --quiet         print only the summary line
  -s, --strict        return non-zero when no YAML files are found
  -h, --help          show this help
  -V, --version       print the version

exit codes:
  0  every file passed
  1  at least one problem was reported
  2  bad usage or unreadable config
EOF
}

yc_trim() {
  local value=$1
  value=${value#"${value%%[![:space:]]*}"}
  value=${value%"${value##*[![:space:]]}"}
  printf '%s' "$value"
}

yc_parse_list() {
  local raw item
  raw=$(yc_trim "$1")
  raw=${raw#[}
  raw=${raw%]}
  local IFS=','
  for item in $raw; do
    item=$(yc_trim "$item")
    item=${item#\"}
    item=${item%\"}
    if [ -n "$item" ]; then
      printf '%s\n' "$item"
    fi
  done
}

yc_load_config() {
  local file=$1 line key value item
  if [ ! -f "$file" ]; then
    printf 'yamlcheck: cannot read config: %s\n' "$file" >&2
    return 2
  fi
  while IFS= read -r line || [ -n "$line" ]; do
    line=$(yc_trim "$line")
    case $line in
      ''|\#*) continue ;;
      \[*) continue ;;
    esac
    key=$(yc_trim "${line%%=*}")
    value=$(yc_trim "${line#*=}")
    case $key in
      max_line_length)
        case $value in
          ''|*[!0-9]*)
            printf 'yamlcheck: bad max_line_length: %s\n' "$value" >&2
            return 2
            ;;
          *)
            YC_MAX_LINE=$value
            ;;
        esac
        ;;
      strict)
        [ "$value" = "true" ] && YC_STRICT=1
        ;;
      ignore_dirs)
        while IFS= read -r item; do
          YC_IGNORE_DIRS+=("$item")
        done < <(yc_parse_list "$value")
        ;;
    esac
  done < "$file"
  return 0
}

yc_collect_files() {
  local root=$1
  local -a prune=()
  local dir
  for dir in "${YC_IGNORE_DIRS[@]}"; do
    prune+=(-name "$dir" -prune -o)
  done
  find "$root" "${prune[@]}" -type f \( -name '*.yml' -o -name '*.yaml' \) -print | sort
}

yc_report() {
  if [ "$YC_QUIET" -eq 1 ]; then
    return 0
  fi
  printf '%s:%s: %s\n' "$1" "$2" "$3"
}

yc_check_file() {
  local file=$1
  local lineno=0
  local problems=0
  local line key indent
  local opens closes depth=0
  local -A seen=()
  while IFS= read -r line || [ -n "$line" ]; do
    lineno=$((lineno + 1))
    case $line in
      *$'\t'*)
        yc_report "$file" "$lineno" "tab character in indentation"
        problems=$((problems + 1))
        ;;
    esac
    if [ "${#line}" -gt "$YC_MAX_LINE" ]; then
      yc_report "$file" "$lineno" "line longer than ${YC_MAX_LINE} characters"
      problems=$((problems + 1))
    fi
    case $line in
      *[[:space:]])
        yc_report "$file" "$lineno" "trailing whitespace"
        problems=$((problems + 1))
        ;;
    esac
    if [[ $line =~ ^([[:space:]]*)([A-Za-z0-9_.-]+):([[:space:]]|$) ]]; then
      indent=${BASH_REMATCH[1]}
      key=${BASH_REMATCH[2]}
      if [ -z "$indent" ]; then
        if [ -n "${seen[$key]:-}" ]; then
          yc_report "$file" "$lineno" "duplicate key: $key"
          problems=$((problems + 1))
        else
          seen[$key]=$lineno
        fi
      fi
    fi
    opens=$(printf '%s' "$line" | tr -cd '([{' | wc -c)
    closes=$(printf '%s' "$line" | tr -cd ')]}' | wc -c)
    depth=$((depth + opens - closes))
    if [ "$depth" -lt 0 ]; then
      yc_report "$file" "$lineno" "unbalanced closing bracket"
      problems=$((problems + 1))
      depth=0
    fi
  done < "$file"
  if [ "$depth" -ne 0 ]; then
    yc_report "$file" "$lineno" "unbalanced opening bracket"
    problems=$((problems + 1))
  fi
  if [ -s "$file" ] && [ -n "$(tail -c 1 -- "$file")" ]; then
    yc_report "$file" "$lineno" "missing newline at end of file"
    problems=$((problems + 1))
  fi
  if [ "$problems" -gt 0 ]; then
    return 1
  fi
  return 0
}

yc_run() {
  local -a targets=()
  local -a files=()
  local target file count=0 bad=0
  if [ "$#" -gt 0 ]; then
    targets=("$@")
  else
    targets=(".")
  fi
  for target in "${targets[@]}"; do
    if [ -d "$target" ]; then
      while IFS= read -r file; do
        files+=("$file")
      done < <(yc_collect_files "$target")
    elif [ -f "$target" ]; then
      files+=("$target")
    else
      printf 'yamlcheck: no such path: %s\n' "$target" >&2
      return 2
    fi
  done
  for file in "${files[@]}"; do
    count=$((count + 1))
    if ! yc_check_file "$file"; then
      bad=$((bad + 1))
    fi
  done
  if [ "$count" -eq 0 ] && [ "$YC_STRICT" -eq 1 ]; then
    printf 'yamlcheck: no YAML files found under %s\n' "${targets[*]}" >&2
    return 1
  fi
  if [ "$YC_QUIET" -eq 0 ]; then
    printf 'checked %d file(s), %d with problems\n' "$count" "$bad"
  fi
  if [ "$bad" -gt 0 ]; then
    return 1
  fi
  return 0
}
