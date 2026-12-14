#!/usr/bin/env bats

# Bats is a testing framework for Bash
# Documentation https://bats-core.readthedocs.io/en/stable/
# Bats libraries documentation https://github.com/ztombol/bats-docs

# For local tests, install bats-core, bats-assert, bats-file, bats-support
# And run this in the add-on root directory:
#   bats ./tests/test.bats
# To exclude release tests:
#   bats ./tests/test.bats --filter-tags '!release'
# For debugging:
#   bats ./tests/test.bats --show-output-of-passing-tests --verbose-run --print-output-on-failure

setup() {
  set -eu -o pipefail

  # Override this variable for your add-on:
  export GITHUB_REPO=RobLoach/ddev-kokoro

  TEST_BREW_PREFIX="$(brew --prefix 2>/dev/null || true)"
  export BATS_LIB_PATH="${BATS_LIB_PATH}:${TEST_BREW_PREFIX}/lib:/usr/lib/bats"
  bats_load_library bats-assert
  bats_load_library bats-file
  bats_load_library bats-support

  export DIR="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." >/dev/null 2>&1 && pwd)"
  export PROJNAME="test-$(basename "${GITHUB_REPO}")"
  mkdir -p "${HOME}/tmp"
  export TESTDIR="$(mktemp -d "${HOME}/tmp/${PROJNAME}.XXXXXX")"
  export DDEV_NONINTERACTIVE=true
  export DDEV_NO_INSTRUMENTATION=true
  export CI=true
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1 || true
  cd "${TESTDIR}"
  run ddev config --project-name="${PROJNAME}" --project-tld=ddev.site
  assert_success
  run ddev start -y
  assert_success
}

health_checks() {
  # Service is healthy and reachable from the web container
  run ddev exec "curl -sf http://kokoro:8880/health"
  assert_success
  assert_output --partial "healthy"

  # The web container knows where the API is
  run ddev exec 'curl -sf "${KOKORO_BASE_URL}/audio/voices"'
  assert_success
  assert_output --partial "af_heart"

  # Web UI is exposed through the DDEV router over HTTP and HTTPS
  run curl -sf "http://${PROJNAME}.ddev.site:8880/web/"
  assert_success
  assert_output --partial "Kokoro"
  run curl -sf "https://${PROJNAME}.ddev.site:8881/web/"
  assert_success
  assert_output --partial "Kokoro"

  # Speech generation works through the OpenAI-compatible API
  run ddev exec "curl -sf -o /tmp/kokoro.mp3 -w '%{content_type}' -H 'Content-Type: application/json' -d '{\"model\":\"kokoro\",\"input\":\"Hello from DDEV.\",\"voice\":\"af_heart\",\"response_format\":\"mp3\"}' http://kokoro:8880/v1/audio/speech"
  assert_success
  assert_output --partial "audio/mpeg"

  # The speak command saves audio from the host
  run ddev kokoro speak --output="${TESTDIR}/speech.wav" "Hello World!"
  assert_success
  assert_file_exists "${TESTDIR}/speech.wav"
  run head -c 4 "${TESTDIR}/speech.wav"
  assert_output "RIFF"

  # The launch command points at the web UI
  DDEV_DEBUG=true run ddev kokoro
  assert_success
  assert_output --partial "https://${PROJNAME}.ddev.site:8881/web/"
}

teardown() {
  set -eu -o pipefail
  ddev delete -Oy "${PROJNAME}" >/dev/null 2>&1
  # Persist TESTDIR if running inside GitHub Actions. Useful for uploading test result artifacts
  # See example at https://github.com/ddev/github-action-add-on-test#preserving-artifacts
  if [ -n "${GITHUB_ENV:-}" ]; then
    [ -e "${GITHUB_ENV:-}" ] && echo "TESTDIR=${HOME}/tmp/${PROJNAME}" >> "${GITHUB_ENV}"
  else
    [ "${TESTDIR}" != "" ] && rm -rf "${TESTDIR}"
  fi
}

@test "install from directory" {
  set -eu -o pipefail
  echo "# ddev add-on get ${DIR} with project ${PROJNAME} in $(pwd)" >&3
  run ddev add-on get "${DIR}"
  assert_success
  run ddev restart -y
  assert_success
  health_checks
}

# bats test_tags=release
@test "install from release" {
  set -eu -o pipefail
  echo "# ddev add-on get ${GITHUB_REPO} with project ${PROJNAME} in $(pwd)" >&3
  run ddev add-on get "${GITHUB_REPO}"
  assert_success
  run ddev restart -y
  assert_success
  health_checks
}
