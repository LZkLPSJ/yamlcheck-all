# yamlcheck-all

Small bash helper that walks a repository and checks every `.yml` and `.yaml`
file it finds. It is meant for people who keep YAML next to their shell
scripts and want one command before a commit.

## Quick start

```sh
git clone https://github.com/LZkLPSJ/yamlcheck-all
cd yamlcheck-all
./bin/yamlcheck .
```

Sample run against a broken nginx log config:

```text
config/nginx/logs.yml:4: tab character in indentation
config/nginx/logs.yml:9: duplicate key: access_log
checked 3 file(s), 1 with problems
```

## Options

| Flag | Meaning |
| --- | --- |
| `-c, --config FILE` | Load settings from a TOML file |
| `-q, --quiet` | Print only the summary line |
| `-s, --strict` | Fail when no YAML files are found |
| `-h, --help` | Show usage |
| `-V, --version` | Print the version |

Positional arguments can be files or directories. Directories are scanned
recursively; `.git`, `node_modules`, `vendor` and `dist` are skipped by default.

## Configuration

`config/yamlcheck.toml` holds the defaults used in this repository:

```toml
max_line_length = 160
strict = true
ignore_dirs = [".git", "node_modules", "vendor", "dist"]
```

Unknown keys are ignored, so the file can grow without breaking older checkouts.

## Exit codes

| Code | Meaning |
| --- | --- |
| `0` | Every file passed |
| `1` | At least one problem was reported |
| `2` | Bad usage or unreadable config |

## Tests

```sh
bash tests/run_tests.sh
```

The suite builds throwaway YAML trees under a temp directory, so it never
touches the files in this repo.
