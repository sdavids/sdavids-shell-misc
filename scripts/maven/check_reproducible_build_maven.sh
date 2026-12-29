#!/usr/bin/env sh

# SPDX-FileCopyrightText: © 2026 Sebastian Davids <sdavids@gmx.de>
# SPDX-License-Identifier: Apache-2.0

# https://maven.apache.org/guides/mini/guide-reproducible-builds.html#how-to-test-my-maven-build-reproducibility

set -eu

readonly base_dir="${1:-$PWD}"

if [ ! -d "${base_dir}" ]; then
  printf "The directory '%s' does not exist.\n" "${base_dir}" >&2
  exit 1
fi

if [ -x "${base_dir}/mvnw" ]; then
  mvn_cmd='./mvnw'
elif command -v mvn >/dev/null 2>&1; then
  mvn_cmd='mvn'
else
  printf "Neither the Maven Wrapper '%s/mvnw' nor 'mvn' could be found.\n" "${base_dir}" >&2
  exit 2
fi
readonly mvn_cmd

(
  cd "${base_dir}"

  "${mvn_cmd}" clean install

  "${mvn_cmd}" clean verify artifact:compare
)
