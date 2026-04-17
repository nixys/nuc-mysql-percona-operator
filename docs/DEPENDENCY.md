# Development Dependencies

This document describes the local tools needed to develop, document, and test the `nuc-mysql-percona-operator` Helm chart.

The repository is designed around a small set of entry points:

- `make lint`
- `make docs`
- `make test-unit`
- `make test-compat`
- `make test-smoke`
- `make test-e2e`

## Dependency Matrix

| Tool | Why it is needed | Required for |
|------|------------------|--------------|
| `git` | repository operations and reading tagged `values.yaml` in compatibility checks | development, `make test-compat` |
| `helm` | linting, templating, install/upgrade flows, `helm-unittest` plugin host | all workflows |
| `helm-unittest` | chart unit test plugin | `make test-unit` |
| `python3` | smoke-test runner | `make test-smoke`, `make test-smoke-fast` |
| `PyYAML` | smoke-test Python dependency | `make test-smoke`, `make test-smoke-fast` |
| `kubeconform` | optional schema validation in smoke tests | `example-kubeconform` |
| `pre-commit` | local git hook manager for auto-regenerating `README.md` on commit | documentation workflow |
| `helm-docs` | README values-table generator | `make docs`, pre-commit hook |
| `docker` | `kind` runtime and fallback runtime for `helm-docs` wrapper | `make test-e2e`, optional `make docs` |
| `kubectl` | cluster verification in e2e tests | `make test-e2e` |
| `kind` | disposable local Kubernetes cluster for e2e | `make test-e2e` |

## Repository Defaults

If you want local behavior close to the repository defaults, use these versions:

- `kubeconform`: `v0.6.7` in CI
- `kindest/node`: `v1.35.0` in `tests/e2e/test-e2e.sh`
- `KUBE_VERSION`: `1.35.2` for `kubeconform`
- `PERCONA_CRD_URL`: `https://raw.githubusercontent.com/percona/percona-xtradb-cluster-operator/main/deploy/crd.yaml`

The chart itself is not tightly pinned to one local Helm binary version, but CI currently uses `alpine/helm:4`.

## Post-Install Notes

The e2e runner fetches the upstream Percona CRD bundle directly from GitHub every time it runs. Make sure the workstation can reach `https://raw.githubusercontent.com/percona/percona-xtradb-cluster-operator/main/deploy/crd.yaml` before you run `make test-e2e`.

The smoke suite skips `pxc.percona.com` kinds in `kubeconform`, because the public CRD catalogs used by `kubeconform` can lag behind the upstream Percona schemas and should not be treated as authoritative validation for Percona custom resources.

## Verification Commands

Use these commands to verify that the local toolchain is complete:

```bash
git --version
helm version
kubectl version --client
kind version
docker version
python3 --version
pre-commit --version
kubeconform -v
helm plugin list
make lint
make test-smoke-fast
```

Run the heavier checks only when their dependencies are available:

```bash
make test-unit
make test-compat
make test-smoke
make test-e2e
make docs
```

## Official References

- [Percona XtraDB Cluster Operator repository](https://github.com/percona/percona-xtradb-cluster-operator)
- [Percona upstream CRD bundle](https://raw.githubusercontent.com/percona/percona-xtradb-cluster-operator/main/deploy/crd.yaml)
- [Helm installation](https://helm.sh/docs/intro/install/)
- [kubectl installation](https://kubernetes.io/docs/tasks/tools/)
- [kind quick start](https://kind.sigs.k8s.io/docs/user/quick-start/)
- [pre-commit installation and usage](https://pre-commit.com/)
- [helm-docs](https://github.com/norwoodj/helm-docs)
- [helm-unittest](https://github.com/helm-unittest/helm-unittest)
- [kubeconform](https://github.com/yannh/kubeconform)
- [Docker Engine and Docker Desktop](https://docs.docker.com/engine/)
