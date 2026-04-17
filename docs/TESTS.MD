# Tests

This chart uses three complementary automated test layers:

- `tests/units/` for fast `helm-unittest` suites and backward-compatibility checks
- `tests/e2e/` for kind-based chart installation against real Percona CRDs
- `tests/smokes/` for smoke scenarios that exercise full render flows

GitLab CI runs linting, unit tests, smoke tests, backward compatibility rendering, and full example rendering. The e2e layer is kept local because it requires Docker, kind, and outbound network access.
The smoke suite skips `PerconaXtraDBCluster`, `PerconaXtraDBClusterBackup`, and `PerconaXtraDBClusterRestore` in `kubeconform` because public schema catalogs for `pxc.percona.com` can lag behind the upstream Percona CRD bundle and should not be treated as authoritative validation.

## Unit Tests

Unit tests live under `tests/units/`.

They focus on chart-owned behavior rather than repeating the full Percona CRD payloads field by field.

## Unit Test Layout

```text
tests/units/
├── backward_compatibility_test.sh
├── example_resources_test.yaml
├── null_override_test.yaml
├── rendering_contract_test.yaml
└── values/
    ├── null_override.values.yaml
    └── rendering_contract.values.yaml
```

## Covered Unit Checks

1. `rendering_contract_test.yaml`
   Verifies the generic rendering helper behavior used by all resource templates:
   - `nameOverride`
   - merged labels and annotations
   - namespace fallback for namespaced resources
   - `finalizers`
   - global and per-resource `apiVersion` overrides

2. `example_resources_test.yaml`
   Uses `values.yaml.example` as a representative fixture and checks that:
   - all expected documents are rendered
   - each supported kind has a stable smoke-level assertion
   - the example stays aligned with the chart contract

3. `null_override_test.yaml`
   Verifies that a higher-precedence values file can suppress one rendered resource by setting its map entry to `null`.

4. `backward_compatibility_test.sh`
   Renders the current chart with `values.yaml` from previous stable git tags and verifies that:
   - old values files still pass `helm lint`
   - old values files still render with `helm template`
   - missing previous major, minor, or patch tags are treated as skip conditions rather than hard failures

## Running Unit Tests

Run all Helm unit suites:

```bash
helm unittest -f 'tests/units/*_test.yaml' .
```

Run the backward-compatibility script:

```bash
sh tests/units/backward_compatibility_test.sh
```

Notes:

- value file paths inside the unit suites are resolved relative to `tests/units/`
- the backward-compatibility script requires git tags to be available locally

## E2E Tests

End-to-end tests live under `tests/e2e/`.

This layer uses a shell runner around `kind` and Helm to validate that the chart can be installed into a real cluster after the upstream Percona CRDs are applied.

## E2E Layout

```text
tests/e2e/
├── kind.yaml
├── test-e2e.sh
└── values/
    └── install.values.yaml
```

## What the E2E Runner Does

`tests/e2e/test-e2e.sh` performs the following steps:

1. Starts a disposable kind cluster from `tests/e2e/kind.yaml`.
2. Installs the upstream Percona CRDs from `https://raw.githubusercontent.com/percona/percona-xtradb-cluster-operator/main/deploy/crd.yaml`.
3. Runs `helm upgrade --install` against the chart root with `tests/e2e/values/install.values.yaml`.
4. Verifies the installed `PerconaXtraDBCluster`, `PerconaXtraDBClusterBackup`, and `PerconaXtraDBClusterRestore` objects with `kubectl get`.
5. Cleans up the kind cluster on exit.

The e2e runner intentionally validates CRD registration and Helm installability only. It does not install the Percona operator deployment and therefore does not assert reconciliation or pod readiness.

## Running E2E Tests

Run the default end-to-end flow:

```bash
bash tests/e2e/test-e2e.sh
```

Pass additional arguments through to `helm upgrade --install`:

```bash
bash tests/e2e/test-e2e.sh --debug
```

The repository also includes a local convenience [Makefile](../Makefile) for these flows:

```bash
make test-e2e
make test-e2e-debug
make test-e2e-help
```

To pass extra arguments to the shell runner through `make`, use `E2E_ARGS`:

```bash
make test-e2e E2E_ARGS="--debug"
```

## E2E Prerequisites

- `kubectl`
- `helm`
- outbound access to fetch the upstream Percona CRD bundle

For local disposable-cluster runs only:

- `docker`
- `kind`

Optional environment overrides:

- `CLUSTER_NAME`
- `K8S_VERSION`
- `PERCONA_CRD_URL`

## Smoke Tests

This chart includes smoke tests under `tests/smokes/`.

The structure is intentionally split into small reusable layers:

- `run/` contains the entry point
- `scenarios/` orchestrates complete smoke flows
- `steps/` contains reusable operations
- `fixtures/` contains dedicated smoke-test values files

## Directory Layout

```text
tests/smokes/
├── helpers/
│   └── argparser.py
├── fixtures/
│   ├── invalid-list-contract.values.yaml
│   ├── null-override.values.yaml
│   └── rendering-contract.values.yaml
├── run/
│   └── smoke.py
├── scenarios/
│   └── smoke.py
├── steps/
│   ├── chart.py
│   ├── helm.py
│   ├── kubeconform.py
│   ├── render.py
│   └── system.py
└── requirements.txt
```

## Covered Scenarios

1. `default-empty`
   Verifies that the chart renders no manifests with default values.

2. `schema-invalid-list-contract`
   Verifies that `values.schema.json` is active and rejects the old list-based contract for top-level resource collections.

3. `rendering-contract`
   Verifies chart-owned behavior rather than CRD payload content:
   - `nameOverride`
   - merged labels and annotations
   - namespace fallback for namespaced resources
   - `finalizers`
   - global and per-resource `apiVersion` override behavior

4. `null-override`
   Verifies that a higher-precedence values file can suppress one example resource while leaving the remaining resources intact.

5. `example-render`
   Renders `values.yaml.example` and verifies that all supported resource kinds are produced from the example configuration.

6. `example-kubeconform`
   Renders `values.yaml.example` and runs `kubeconform` with the same default catalog as CI, while skipping `pxc.percona.com` kinds because those public schemas may be incomplete or stale relative to the upstream Percona CRD bundle.

## Prerequisites

- `python3`
- `helm`
- `kubeconform` for the `example-kubeconform` scenario
- `PyYAML`

Install Python dependency:

```bash
pip3 install -r tests/smokes/requirements.txt
```

## How the Suite Works

The smoke runner does not execute Helm directly in the repository root.

Instead it stages a temporary clean copy of the chart that includes only:

- `Chart.yaml`
- `values.yaml`
- `values.yaml.example`
- `values.schema.json`
- `templates/`

This keeps smoke tests isolated from unrelated files in the repository root and makes Helm execution deterministic.

## Running All Smoke Tests

From the repository root:

```bash
python3 tests/smokes/run/smoke.py
```

Equivalent `Makefile` targets:

```bash
make test-smoke
make test-smoke-fast
```
