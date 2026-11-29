#!/bin/sh
set -e

if [ "$#" -gt 1 ]; then
    printf 'Использование: %s [kubeconfig]\n' "${0##*/}" >&2
    exit 2
fi
cfg=${1:-}
if [ -n "$cfg" ] && [ ! -r "$cfg" ]; then
    printf 'Не удалось прочитать kubeconfig: %s\n' "$cfg" >&2
    exit 2
fi

if [ -n "${IRVS_SECRET_ENV_FILE:-}" ]; then
    env_file=$(realpath -e -- "$IRVS_SECRET_ENV_FILE")
    set -a
    . "$env_file"
    set +a
fi

set -u
: "${DB_USER:?Укажите DB_USER в env-файле}"
: "${DB_NAME:?Укажите DB_NAME в env-файле}"
: "${DB_PASSWORD:?Укажите DB_PASSWORD в env-файле}"

template="$(dirname "$0")/../k8s/postgres-auth.yaml.tmpl"
DB_USER_B64=$(printf '%s' "$DB_USER" | base64 -w 0)
DB_NAME_B64=$(printf '%s' "$DB_NAME" | base64 -w 0)
DB_PASSWORD_B64=$(printf '%s' "$DB_PASSWORD" | base64 -w 0)
export DB_USER_B64 DB_NAME_B64 DB_PASSWORD_B64
secret_manifest=$(envsubst '${DB_USER_B64} ${DB_NAME_B64} ${DB_PASSWORD_B64}' < "$template")

set --
if [ -n "$cfg" ]; then
    set -- "--kubeconfig=$cfg"
fi
printf '%s\n' "$secret_manifest" |
    kubectl "$@" apply \
        --server-side \
        --field-manager=k8s-secrets \
        --force-conflicts \
        -f -
