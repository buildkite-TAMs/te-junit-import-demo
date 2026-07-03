# Test Engine Lab: Importing JUnit XML (language-agnostic)

A hands-on lab that shows the **most universal** way to get test analytics into
**Buildkite Test Engine**: produce a **JUnit XML** report with *any* test runner,
then upload it with a single `curl`. No native collector, no gem, no plugin
required — if your tool can emit JUnit XML, it can feed Test Engine.

This demo uses **pytest** because it's tiny and readable, but the upload step is
identical whether the XML came from pytest, Jest, `go test` + gotestsum, PHPUnit,
NUnit, Maven Surefire, or a hand-written report.

**Time:** ~15 minutes · **Level:** beginner · **Agent:** any Linux agent with Docker (`queue: aws`)

---

## What's in this repo

```
te-junit-import-demo/
├── src/temperature.py            # trivial code under test
├── tests/test_temperature.py     # 4 passing tests + 1 opt-in flaky test
├── conftest.py / pytest.ini      # make the tests runnable from the repo root
├── sample-junit.xml              # reference of the XML shape we upload
└── .buildkite/
    ├── pipeline.yml              # runs pytest in python:3.12-slim, then uploads
    └── steps/run.sh              # ← the JUnit + curl-upload wiring lives here
```

Nothing in `src/` or `tests/` knows about Test Engine. The entire integration is
two things in `.buildkite/steps/run.sh`:

```sh
# 1. any runner that emits JUnit XML
pytest --junitxml=junit.xml

# 2. POST that XML to the analytics API
curl -X POST \
  -H "Authorization: Token token=\"$JUNIT_ANALYTICS_TOKEN\"" \
  -F "data=@junit.xml" -F "format=junit" \
  -F "run_env[CI]=buildkite" -F "run_env[key]=$BUILDKITE_BUILD_ID" \
  ...run_env fields... \
  https://analytics-api.buildkite.com/v1/uploads
```

---

## The JUnit import path in one paragraph

Test Engine accepts test results either from a **native collector** (Ruby, JS,
Python, Go, Swift, .NET, etc.) or from an **import** of JUnit XML / JSON. The
import path is a plain HTTP upload: `POST` a `multipart/form-data` request to
`https://analytics-api.buildkite.com/v1/uploads` with `format=junit`, the file as
`data=@junit.xml`, an `Authorization: Token token="…"` header holding the **test
suite API token**, and `run_env[...]` fields that attach the results to a specific
Buildkite build. The two **mandatory** `<testcase>` attributes are `classname`
and `name`. (JUnit import has no span data — for that use JSON import or a native
collector.)

---

## Lab steps

### 1. Create a Test Engine suite and grab its token

1. In Buildkite (**org: `tam-sandbox`**), go to **Test Engine → New suite**.
2. Name it `junit-import-demo`. For framework, choose **Other / JUnit**.
3. Copy the **API token** it shows you — this is the value of your
   `JUNIT_ANALYTICS_TOKEN` secret below.

### 2. Make the token available to the pipeline (as a Buildkite secret)

The token is stored encrypted in the cluster and pulled at job start — never
committed, never a plain env var.

1. Create a cluster secret holding the suite token. Its key **cannot** start with
   `BUILDKITE`/`BK`, so we call it `JUNIT_ANALYTICS_TOKEN`:

   ```bash
   curl -H "Authorization: Bearer $TOKEN" \
     -X POST "https://api.buildkite.com/v2/organizations/tam-sandbox/clusters/<CLUSTER_ID>/secrets" \
     -H "Content-Type: application/json" \
     -d '{
       "key": "JUNIT_ANALYTICS_TOKEN",
       "value": "<the suite api_token from step 1>",
       "policy": "- pipeline_slug: te-junit-import-demo"
     }'
   ```
   (Or create it in the UI: **Cluster → Secrets → New secret**.)

2. The pipeline declares `secrets: [JUNIT_ANALYTICS_TOKEN]`, which injects it as a
   job env var, and the docker plugin re-exports it into the container via
   `environment:`. `.buildkite/steps/run.sh` then reads it and puts it in the
   `Authorization` header.

   > ⚠️ **Gotcha — `$` vs `$$`.** `buildkite-agent pipeline upload` interpolates
   > `$VARIABLE` at **upload time**, *before* the secret is injected at runtime.
   > If you inline the curl in `pipeline.yml`, `$JUNIT_ANALYTICS_TOKEN` would
   > expand to an empty string and silently upload nothing — you must escape it as
   > `$$JUNIT_ANALYTICS_TOKEN`. **This repo sidesteps that entirely by putting the
   > command in a committed script** (`.buildkite/steps/run.sh`); script file
   > contents aren't interpolated at upload time, so plain single-`$` is safe.

### 3. Push this repo and create the pipeline

```sh
# from inside te-junit-import-demo/
git init && git add . && git commit -m "JUnit XML import + Test Engine demo"
git remote add origin git@github.com:buildkite-TAMs/te-junit-import-demo.git
git push -u origin main
```

Create a pipeline (org `tam-sandbox`) pointing at the repo; `.buildkite/pipeline.yml`
is picked up automatically.

### 4. Run a build

Trigger a build on `main`. Watch the `:junit: JUnit XML → Test Engine` step:

```
--- :python: Running tests and writing JUnit XML
tests/test_temperature.py ....                                           [100%]
4 passed in 0.01s
--- :buildkite: Uploading JUnit XML to Test Engine
--- :white_check_mark: Upload complete
```

### ✅ Checkpoint

- The build is **green** (4 passed).
- In **Test Engine → junit-import-demo** you see a **run** for this build, with
  all 4 tests, their durations, and the branch/commit/build attached.

If the run appears but has no branch/commit, the `run_env[...]` fields aren't
reaching the API — check that `propagate-environment: true` is set so the
`BUILDKITE_*` CI vars exist inside the container.

---

## Stretch lab: flaky-test detection

Test Engine spots tests that pass and fail without code changes. Let's create one.

1. Turn on the flaky test by setting an env var on the pipeline (or the build):

   ```
   RUN_FLAKY_LAB=true
   ```

   `test_sometimes_passes_sometimes_fails` fails ~30% of the time on purpose.
   (`run.sh` runs pytest with `|| true` so a failing run still uploads its XML.)

2. Trigger the build **6–10 times** on `main`. Some pass, some fail.

3. Open **Test Engine → junit-import-demo → Flaky tests**. After a few mixed runs
   the test is flagged **flaky**, with its reliability percentage and run history.

### 🎯 Stretch challenge

Add **upload-level custom tags** so you can slice results in Test Engine. In
`.buildkite/steps/run.sh`, add extra `-F` fields to the curl:

```sh
  -F "tags[team]=platform" \
  -F "tags[language]=python" \
```

Re-run and confirm you can filter by those tags in Test Engine.

---

## What you learned

- The JUnit **import** path is just an HTTP upload: `format=junit` + `data=@file`
  + an `Authorization: Token token="…"` header — **no native collector needed**.
- Results are attributed to a build via the `run_env[...]` fields, which is why
  `propagate-environment` matters when running inside Docker.
- Flaky detection needs **multiple runs** of the same test to build history.

**Talking point for customers:** "Do you have to rewrite your tests to adopt Test
Engine?" No — *any* CI job that can drop a JUnit XML file can pipe results in with
one curl. It's the fastest possible on-ramp for a heterogeneous, multi-language
estate, and a great first step before adopting the richer native collectors.
