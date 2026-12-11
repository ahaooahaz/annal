#!/usr/bin/env bash

set -euo pipefail

kitty_conf_dir="${XDG_CONFIG_HOME:-$HOME/.config}/kitty"
kitty @ ls | "${kitty_conf_dir}/kitty-convert-dump.py" >"${kitty_conf_dir}/session.conf"

kitty @ send-text "#kitty session dumped\x0d"
