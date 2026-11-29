# Tasks API

REST API для списка задач с PostgreSQL.

## ДЗ №1. Запуск в Docker Compose

Для `make up` нужны Docker Compose и Go. Команда запускает PostgreSQL, применяет миграции и запускает API. При запуске API на хосте используется `make run` с доступной базой, к которой уже применены миграции.

## ДЗ №2. Развёртывание в Kubernetes

- [k8s/app.yaml](k8s/app.yaml) описывает Deployment с двумя репликами и внутренний Service `tasks-api` на порту `8080`. API подключается к базе по адресу `postgres:5432`.
- [k8s/postgres.yaml](k8s/postgres.yaml) описывает StatefulSet и headless Service `postgres`. Из `volumeClaimTemplates` StatefulSet создаёт PVC `data-postgres-0` на 1 ГиБ через `local-path`.

- [k8s/migrate.yaml](k8s/migrate.yaml) описывает Job, который ждёт PostgreSQL и выполняет SQL-миграцию из образа API. SQL-миграции и клиент PostgreSQL добавляет [Dockerfile](Dockerfile).

## Swagger UI

![Swagger UI](images/swagger.png)

## Лицензия

[MIT](LICENSE)
