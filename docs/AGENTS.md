# Agent Guide

This file is the reference baseline for Helm chart repositories that follow a single-chart layout with layered tests under `tests/units`, `tests/e2e`, and `tests/smokes`.

Adapt names, chart-specific commands, and operator details to the target project, but keep the structure, discipline, and decision rules consistent unless the repository clearly uses another pattern.

## Repository Shape

Prefer a single root chart with this baseline structure:

```text
.
├── Chart.yaml
├── values.yaml
├── values.schema.json
├── values.yaml.example
├── templates/
├── tests/
│   ├── units/
│   ├── e2e/
│   └── smokes/
└── docs/
```

Keep documentation and automation aligned with the actual tree. If a directory or workflow is removed, update both the docs and CI in the same change.

## Repository Standard

Treat this repository as a template for similar chart repositories:

- one chart at the repository root
- one clear values contract
- one example values file that exercises the full supported surface
- one helper layer for shared template behavior
- one documented test pyramid with fast checks in CI and heavier checks local-first

## Percona Rules

For Percona PXC chart repositories, keep these assumptions explicit:

- chart rendering support and operator reconciliation are different concerns
- CRD registration and controller installation are separate from chart rendering
- the chart does not install the Percona operator or CRDs
- per-kind `apiVersion` overrides are part of the public contract, not a workaround
- `kubeconform` does not validate `pxc.percona.com` resources from the default public catalogs, so e2e coverage must keep applying the upstream CRD bundle from `https://raw.githubusercontent.com/percona/percona-xtradb-cluster-operator/main/deploy/crd.yaml`

## Final Verification

Before finishing a change in this repository, prefer to run a compact validation set such as:

```bash
git diff --check
helm lint . -f values.yaml.example
helm template nuc-mysql-percona-operator . -f values.yaml.example
bash -n tests/e2e/test-e2e.sh
sh -n tests/units/backward_compatibility_test.sh
python3 -m py_compile tests/smokes/helpers/argparser.py tests/smokes/run/smoke.py tests/smokes/scenarios/smoke.py tests/smokes/steps/*.py
```
