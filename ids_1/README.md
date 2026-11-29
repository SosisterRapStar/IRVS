# Tasks API

REST API для списка задач с PostgreSQL.

## ДЗ №1. Запуск в Docker Compose

Для `make up` нужны Docker Compose и Go. Команда запускает PostgreSQL, применяет миграции и запускает API. При запуске API на хосте используется `make run` с доступной базой, к которой уже применены миграции.

## ДЗ №2. Развёртывание в Kubernetes

- [k8s/app.yaml](k8s/app.yaml) описывает Deployment с двумя репликами и внутренний Service `tasks-api` на порту `8080`. API подключается к базе по адресу `postgres:5432`.
- [k8s/postgres.yaml](k8s/postgres.yaml) описывает StatefulSet и headless Service `postgres`. Из `volumeClaimTemplates` StatefulSet создаёт PVC `data-postgres-0` на 1 ГиБ через `local-path`.
- [k8s/migrate.yaml](k8s/migrate.yaml) описывает Job, который ждёт PostgreSQL и выполняет SQL-миграцию из образа API. SQL-миграции и клиент PostgreSQL добавляет [Dockerfile](Dockerfile).

Из каталога `ids_1` примените манифесты по порядку. Блок развёртывает API после успешного завершения Job.

```sh
sh -eu <<'SH'
kubectl -n timoshenkov apply \
  -f k8s/postgres.yaml \
  -f k8s/migrate.yaml

kubectl -n timoshenkov wait \
  --for=condition=complete \
  job/tasks-api-migrate-000001 \
  --timeout=360s

kubectl -n timoshenkov apply -f k8s/app.yaml
kubectl -n timoshenkov rollout status deployment/tasks-api --timeout=180s
SH
```

Завершённый Job сохраняется, поэтому масштабирование API и повторный `kubectl apply` не запускают миграцию заново. Если создаёте базу на новом пустом PVC в том же namespace, удалите старый Job `tasks-api-migrate-000001` перед повторным применением манифестов.

### Проверка сохранности данных

В отдельном терминале откройте порт API и оставьте команду запущенной на время проверки.

```sh
kubectl -n timoshenkov port-forward svc/tasks-api 8080:8080
```

Создайте запись, запомните UID Pod и PVC, затем пересоздайте Pod базы. Для извлечения `id` из JSON нужен `python3`.

```sh
sh -eu <<'SH'
k() {
  kubectl -n timoshenkov "$@"
}
api=http://127.0.0.1:8080
created=$(curl -fsS -H 'Content-Type: application/json' \
  -d '{"title":"IRVS HW2 persistence check"}' "$api/tasks")
printf '%s\n' "$created"
task_id=$(printf '%s\n' "$created" | python3 -c '
import json, sys
task_id = json.load(sys.stdin)["id"]
if type(task_id) is not int or task_id <= 0:
    sys.exit("API вернул некорректный id задачи")
print(task_id)
')

old_pod_uid=$(k get pod postgres-0 -o jsonpath='{.metadata.uid}')
old_pvc_uid=$(k get pvc data-postgres-0 -o jsonpath='{.metadata.uid}')
test -n "$old_pod_uid"
test -n "$old_pvc_uid"
k delete pod postgres-0
k wait --for=create pod/postgres-0 --timeout=180s
k wait --for=condition=Ready pod/postgres-0 --timeout=180s
k wait --for=condition=Available deployment/tasks-api --timeout=180s

new_pod_uid=$(k get pod postgres-0 -o jsonpath='{.metadata.uid}')
new_pvc_uid=$(k get pvc data-postgres-0 -o jsonpath='{.metadata.uid}')
stored=$(curl -fsS --retry 10 --retry-delay 2 "$api/tasks/$task_id")
printf 'Pod: %s → %s\nPVC: %s → %s\n%s\n' \
  "$old_pod_uid" "$new_pod_uid" "$old_pvc_uid" "$new_pvc_uid" "$stored"
test -n "$new_pod_uid"
test "$old_pod_uid" != "$new_pod_uid"
test "$old_pvc_uid" = "$new_pvc_uid"
test "$created" = "$stored"
printf 'Запись %s сохранилась после пересоздания Pod PostgreSQL.\n' "$task_id"
SH
```

UID Pod меняется, UID PVC остаётся прежним, а `GET /tasks/{id}` возвращает ту же запись, что и `POST /tasks`.

## Swagger UI

![Swagger UI](images/swagger.png)

## Лицензия

[MIT](LICENSE)
