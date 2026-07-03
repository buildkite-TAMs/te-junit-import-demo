#!/usr/bin/env bash
# Run the tests, produce a JUnit XML report, and upload it to Test Engine.
#
# This file is a COMMITTED script, so its contents are NOT interpolated by
# `buildkite-agent pipeline upload`. That means we can use plain single-$
# variables here (JUNIT_ANALYTICS_TOKEN, BUILDKITE_* CI vars) — the shell
# expands them at RUNTIME inside the container, where the secret exists.
set -euo pipefail

echo "--- :package: Installing dependencies (pytest + curl)"
# python:3.12-slim ships neither pytest nor curl, so bootstrap them.
pip install --quiet --root-user-action=ignore pytest
apt-get update -qq && apt-get install -y -qq curl >/dev/null

echo "--- :python: Running tests and writing JUnit XML"
# pytest's --junitxml flag emits a standard JUnit XML report. Any runner that
# can emit JUnit XML works here; the upload below is framework-agnostic.
# `|| true` so an intentionally-failing flaky run still uploads its results.
pytest --junitxml=junit.xml || true

echo "--- :buildkite: Uploading JUnit XML to Test Engine"
if [[ -z "${JUNIT_ANALYTICS_TOKEN:-}" ]]; then
  echo "JUNIT_ANALYTICS_TOKEN is empty — skipping upload (blank-token smoke test?)."
  echo "Set the JUNIT_ANALYTICS_TOKEN cluster secret to enable the upload."
  exit 0
fi

# POST the report as multipart/form-data to the analytics uploads endpoint.
# The run_env[...] fields attach the results to this specific Buildkite build
# (branch / commit / build number) so Test Engine can show CI context.
curl \
  -X POST \
  --fail-with-body \
  -H "Authorization: Token token=\"$JUNIT_ANALYTICS_TOKEN\"" \
  -F "data=@junit.xml" \
  -F "format=junit" \
  -F "run_env[CI]=buildkite" \
  -F "run_env[key]=$BUILDKITE_BUILD_ID" \
  -F "run_env[url]=$BUILDKITE_BUILD_URL" \
  -F "run_env[branch]=$BUILDKITE_BRANCH" \
  -F "run_env[commit_sha]=$BUILDKITE_COMMIT" \
  -F "run_env[number]=$BUILDKITE_BUILD_NUMBER" \
  -F "run_env[job_id]=$BUILDKITE_JOB_ID" \
  -F "run_env[message]=$BUILDKITE_MESSAGE" \
  https://analytics-api.buildkite.com/v1/uploads

echo ""
echo "--- :white_check_mark: Upload complete"
