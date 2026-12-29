#!/usr/bin/env sh

# SPDX-FileCopyrightText: © 2026 Sebastian Davids <sdavids@gmx.de>
# SPDX-License-Identifier: Apache-2.0

set -eu

while getopts ':f:t:' opt; do
  case "${opt}" in
    f)
      file="${OPTARG}"
      ;;
    t)
      timeout="${OPTARG}"
      ;;
    ?)
      echo "Usage: $0 -f <file> [-t <seconds>]" >&2
      exit 1
      ;;
  esac
done

readonly file="${file:?FILE is required}"
readonly timeout="${timeout:-}"

if [ -n "${timeout}" ]; then
  case "${timeout}" in
    *[!0-9]*)
      printf "The timeout '%s' is not a non-negative integer.\n" "${timeout}" >&2
      exit 2
      ;;
  esac
fi

wait_with_fswatch() {
  # fswatch can't watch a path that doesn't exist yet, so watch the
  # parent directory and re-check the file after every event
  parent_dir=$(dirname "${file}")

  until [ -e "${file}" ]; do
    fswatch --one-event --format= "${parent_dir}" >/dev/null &
    fswatch_pid=$!
    # shellcheck disable=SC2064
    trap "kill '${fswatch_pid}' 2>/dev/null || true; exit 1" TERM
    wait "${fswatch_pid}"
    trap - TERM
  done
}

wait_with_inotify() {
  # inotifywait can't watch a path that doesn't exist yet, so watch the
  # parent directory and re-check the file after every event
  parent_dir=$(dirname "${file}")

  until [ -e "${file}" ]; do
    inotifywait --quiet --event create --event moved_to --format= "${parent_dir}" >/dev/null &
    inotifywait_pid=$!
    # shellcheck disable=SC2064
    trap "kill '${inotifywait_pid}' 2>/dev/null || true; exit 1" TERM
    wait "${inotifywait_pid}"
    trap - TERM
  done
}

wait_for_file() {
  if [ -e "${file}" ]; then
    return 0
  fi

  if command -v fswatch >/dev/null 2>&1; then
    wait_with_fswatch
  elif command -v inotifywait >/dev/null 2>&1; then
    wait_with_inotify
  else
    until [ -e "${file}" ]; do
      sleep 1
    done
  fi
}

if [ -z "${timeout}" ]; then
  wait_for_file
  exit 0
fi

readonly deadline=$(($(date +%s) + timeout))

wait_for_file &
wait_for_file_pid=$!

while kill -0 "${wait_for_file_pid}" 2>/dev/null; do
  if [ "$(date +%s)" -ge "${deadline}" ]; then
    kill "${wait_for_file_pid}" 2>/dev/null || true
    printf "The file '%s' did not appear within %s seconds.\n" "${file}" "${timeout}" >&2
    exit 3
  fi
  sleep 1
done

wait "${wait_for_file_pid}"
