#!/usr/bin/env bash

set -o errexit
set -o nounset
set -o pipefail

ROOT_DIR="$(git rev-parse --show-toplevel)"
SCRIPT_DIR="${ROOT_DIR}/tests/e2e"
CLUSTER_CREATED=false
CLUSTER_NAME="${CLUSTER_NAME:-$(mktemp -u "nuc-mysql-percona-operator-e2e-XXXXXXXXXX" | tr "[:upper:]" "[:lower:]")}"
K8S_VERSION="${K8S_VERSION:-v1.35.0}"
PERCONA_CRD_URL="${PERCONA_CRD_URL:-https://raw.githubusercontent.com/percona/percona-xtradb-cluster-operator/main/deploy/crd.yaml}"
E2E_NAMESPACE="nuc-mysql-percona-operator-e2e"
RELEASE_NAME="nuc-mysql-percona-operator-e2e"
VALUES_FILE="tests/e2e/values/install.values.yaml"

RED='[0;31m'
YELLOW='[0;33m'
RESET='[0m'

log_error() { echo -e "${RED}Error:${RESET} $1" >&2; }
log_info() { echo -e "$1"; }
log_warn() { echo -e "${YELLOW}Warning:${RESET} $1" >&2; }

show_help() {
  echo "Usage: $(basename "$0") [helm upgrade/install options]"
  echo ""
  echo "Create a kind cluster, install the upstream Percona CRDs, and run Helm install/upgrade against the root chart."
  echo "Unknown arguments are passed through to 'helm upgrade --install'."
  echo ""
  echo "Environment overrides:"
  echo "  CLUSTER_NAME      Kind cluster name"
  echo "  K8S_VERSION       kindest/node tag"
  echo "  PERCONA_CRD_URL   Upstream CRD bundle URL"
  echo ""
}

verify_prerequisites() {
  for bin in docker kind kubectl helm; do
    if ! command -v "${bin}" >/dev/null 2>&1; then
      log_error "${bin} is not installed"
      exit 1
    fi
  done
}

wait_for_crd_established() {
  local crd="$1"
  local status=""

  for _ in $(seq 1 60); do
    status="$(
      kubectl get "crd/${crd}" \
        -o jsonpath='{range .status.conditions[*]}{.type}={.status}{"\n"}{end}' 2>/dev/null \
        | awk -F= '$1 == "Established" { print $2; exit }'
    )"

    if [ "${status}" = "True" ]; then
      return 0
    fi

    sleep 2
  done

  log_error "timed out waiting for CRD ${crd} to become Established"
  kubectl get "crd/${crd}" -o yaml || true
  exit 1
}

cleanup() {
  local exit_code=$?

  if [ "${exit_code}" -ne 0 ] && [ "${CLUSTER_CREATED}" = true ]; then
    dump_cluster_state || true
  fi

  log_info "Cleaning up resources"

  if [ "${CLUSTER_CREATED}" = true ]; then
    log_info "Removing kind cluster ${CLUSTER_NAME}"
    if kind get clusters | grep -q "${CLUSTER_NAME}"; then
      kind delete cluster --name="${CLUSTER_NAME}"
    else
      log_warn "kind cluster ${CLUSTER_NAME} not found"
    fi
  fi

  exit "${exit_code}"
}

dump_cluster_state() {
  log_warn "Dumping Percona custom resources from ${CLUSTER_NAME}"
  kubectl get perconaxtradbclusters.pxc.percona.com,perconaxtradbclusterbackups.pxc.percona.com,perconaxtradbclusterrestores.pxc.percona.com -A || true
}

create_kind_cluster() {
  log_info "Creating kind cluster ${CLUSTER_NAME}"

  if kind get clusters | grep -q "${CLUSTER_NAME}"; then
    log_error "kind cluster ${CLUSTER_NAME} already exists"
    exit 1
  fi

  kind create cluster \
    --name="${CLUSTER_NAME}" \
    --config="${SCRIPT_DIR}/kind.yaml" \
    --image="kindest/node:${K8S_VERSION}" \
    --wait=60s

  CLUSTER_CREATED=true
  echo
}

install_percona_crds() {
  log_info "Installing Percona CRDs from ${PERCONA_CRD_URL}"
  kubectl apply --server-side -f "${PERCONA_CRD_URL}"

  for crd in \
    perconaxtradbclusters.pxc.percona.com \
    perconaxtradbclusterbackups.pxc.percona.com \
    perconaxtradbclusterrestores.pxc.percona.com; do
    wait_for_crd_established "${crd}"
  done

  echo
}

ensure_namespace() {
  log_info "Ensuring namespace ${E2E_NAMESPACE} exists"
  kubectl get namespace "${E2E_NAMESPACE}" >/dev/null 2>&1 || kubectl create namespace "${E2E_NAMESPACE}"
  echo
}

install_chart() {
  local helm_args=(
    upgrade
    --install
    "${RELEASE_NAME}"
    "${ROOT_DIR}"
    --namespace "${E2E_NAMESPACE}"
    -f "${ROOT_DIR}/${VALUES_FILE}"
    --wait
    --timeout 300s
  )

  if [ "$#" -gt 0 ]; then
    helm_args+=("$@")
  fi

  log_info "Building chart dependencies"
  helm dependency build "${ROOT_DIR}"
  echo

  log_info "Installing chart with Helm"
  helm "${helm_args[@]}"
  echo
}

verify_release_resources() {
  log_info "Verifying installed Percona custom resources"
  kubectl -n "${E2E_NAMESPACE}" get perconaxtradbcluster e2e-cluster
  kubectl -n "${E2E_NAMESPACE}" get perconaxtradbclusterbackup e2e-backup
  kubectl -n "${E2E_NAMESPACE}" get perconaxtradbclusterrestore e2e-restore
  echo
}

parse_args() {
  for arg in "$@"; do
    case "${arg}" in
      -h|--help)
        show_help
        exit 0
        ;;
    esac
  done
}

main() {
  parse_args "$@"
  verify_prerequisites

  trap cleanup EXIT

  create_kind_cluster
  install_percona_crds
  ensure_namespace
  install_chart "$@"
  verify_release_resources

  log_info "End-to-end checks completed successfully"
}

main "$@"
