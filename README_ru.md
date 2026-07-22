# universal-app Helm Chart

<!-- markdownlint-disable MD033 -->
<div align="center">
  <img src="./icon.png" alt="universal-app-chart icon" width="256" />
</div>
<!-- markdownlint-enable MD033 -->

> 🌐 [English version](README.md)

Универсальный Helm-чарт для многокомпонентных приложений (Laravel framework, FastAPI, Web, Workers).  
Построен по принципу **справочника значений** - `values.yaml` является единственной точкой конфигурации.

---

## Содержание

- [universal-app Helm Chart](#universal-app-helm-chart)
  - [Содержание](#содержание)
  - [Требования](#требования)
  - [Установка](#установка)
  - [Архитектура](#архитектура)
    - [Приоритет значений](#приоритет-значений)
  - [Конфигурация](#конфигурация)
    - [Global](#global)
    - [Components](#components)
      - [Resources - защитное правило](#resources---защитное-правило)
    - [Sidecar контейнеры](#sidecar-контейнеры)
    - [Init контейнеры](#init-контейнеры)
    - [Ingress](#ingress)
    - [Gateway API](#gateway-api)
    - [Persistent Volume Claims](#persistent-volume-claims)
    - [Migrations](#migrations)
      - [Helm hooks vs ArgoCD](#helm-hooks-vs-argocd)
      - [Зависимости джобы](#зависимости-джобы)
    - [CronJobs](#cronjobs)
    - [Cilium Network Policy](#cilium-network-policy)
    - [Service Account](#service-account)
  - [Secrets](#secrets)
    - [SOPS](#sops)
    - [External Secrets Operator](#external-secrets-operator)
  - [Отладка](#отладка)

---

## Требования

| Зависимость | Версия |
| --- | --- |
| Helm | >= 3.0 |
| Kubernetes | >= 1.24 |
| External Secrets Operator | >= 0.9 (опционально) |
| helm-secrets + SOPS | любая (опционально) |
| Cilium | >= 1.13 (опционально) |
| Gateway API CRDs | >= 1.0 (опционально) |

---

## Установка

```bash
# Базовая установка
helm install myapp ./universal-app -f values.yaml

# С SOPS-шифрованием
helm secrets install myapp ./universal-app -f values.yaml

# Dry-run
helm template myapp ./universal-app -f values.yaml --debug
```

---

## Архитектура

Чарт генерирует ресурсы динамически на основе словарей в `values.yaml`.  
Добавление нового компонента или джобы не требует изменений в шаблонах - достаточно добавить новый ключ.

```tree
values.yaml
├── global.*               → глобальные дефолты, наследуются всеми компонентами
├── global.sidecars.<key>  → именованные глобальные sidecar-контейнеры
├── components.<key>       → Deployment + Service на каждый ключ
├── ingress.<key>          → Ingress на каждый ключ
├── gateway.<key>          → Gateway API route на каждый ключ
├── persistent[]           → PersistentVolumeClaim, монтируется по target: <key>
├── migrations             → Helm/ArgoCD hook Job
├── cronjobs.<key>         → CronJob на каждый ключ
├── ciliumNetworkPolicy    → CiliumNetworkPolicy
└── serviceAccount         → ServiceAccount
```

### Приоритет значений

```text
component.nodeSelector > global.nodeSelector
component.image        > global.image
component.hostAliases  > global.hostAliases
component.externalSecrets.* > global.externalSecrets.*
...
```

---

## Конфигурация

### Global

| Параметр | Описание | Дефолт |
| --- | --- | --- |
| `global.nameOverride` | Переопределить имя чарта | `""` |
| `global.fullnameOverride` | Переопределить полное имя релиза | `""` |
| `global.image.repository` | Полный путь к образу включая имя | `""` |
| `global.image.tag` | Тег образа | `latest` |
| `global.image.pullPolicy` | Политика загрузки образа | `IfNotPresent` |
| `global.registryCreds` | Список imagePullSecrets | `[]` |
| `global.updateStrategy` | Стратегия обновления по умолчанию | `RollingUpdate` |
| `global.nodeSelector` | Селектор нод | `{}` |
| `global.tolerations` | Tolerations | `[]` |
| `global.affinity` | Правила affinity | `{}` |
| `global.hostAliases` | Записи /etc/hosts для всех подов | `[]` |
| `global.podSecurityContext` | SecurityContext на уровне пода | `{}` |
| `global.securityContext` | SecurityContext на уровне контейнера | `{}` |
| `global.sidecars` | Именованные глобальные sidecar-контейнеры | `{}` |
| `global.extraPodLabels` | Дополнительные лейблы для всех подов | `{}` |
| `global.extraLabels` | Дополнительные лейблы для всех ресурсов | `{}` |
| `global.extraAnnotations` | Дополнительные аннотации для всех ресурсов | `{}` |
| `global.extraDeploymentAnnotations` | Аннотации для всех Deployment'ов | `{}` |
| `global.extraVolumes` | Дополнительные volumes для всех подов | `[]` |
| `global.extraVolumeMounts` | Дополнительные volumeMounts для всех контейнеров | `[]` |
| `global.envs` | ENV-переменные → глобальный ConfigMap | `{}` |
| `global.secrets` | SOPS-зашифрованные секреты → глобальный Secret | `{}` |
| `global.externalSecrets` | Настройки Vault / YC Lockbox + ESO | см. ниже |

---

### Components

Каждый ключ в `components` генерирует отдельный **Deployment + Service**.  
Ключ становится суффиксом имени ресурса: `<fullname>-<key>`.

```yaml
components:
  fpm:     # → myapp-universal-app-fpm
  web:     # → myapp-universal-app-web
  worker:  # → myapp-universal-app-worker
  horizon: # → myapp-universal-app-horizon  (просто добавить ключ)
```

Все компоненты **отключены по умолчанию**.

| Параметр | Описание | Дефолт |
| --- | --- | --- |
| `enabled` | Включить компонент | `false` |
| `replicaCount` | Количество реплик (игнорируется если включён HPA) | `1` |
| `image` | Образ компонента (fallback к `global.image`) | `{}` |
| `command` / `args` | Переопределение entrypoint и аргументов | `[]` |
| `updateStrategy` | Стратегия обновления (fallback к `global.updateStrategy`) | `{}` |
| `terminationGracePeriod` | `terminationGracePeriodSeconds` пода | `""` |
| `resources` | Запросы и лимиты ресурсов (пустой блок → minimums) | `{}` |
| `autoscaling` | HPA — CPU / Memory утилизация | `enabled: false` |
| `pdb` | PodDisruptionBudget — `minAvailable` или `maxUnavailable` | `enabled: false` |
| `nodeSelector` / `tolerations` / `affinity` | Размещение на нодах (fallback к global) | `{}` / `[]` / `{}` |
| `hostAliases` | Переопределяет `global.hostAliases` если непустой | `[]` |
| `podSecurityContext` / `securityContext` | Контексты безопасности (fallback к global) | `{}` |
| `envs` | Локальные ENV → ConfigMap `<fullname>-<key>-env` | `{}` |
| `secrets` | Локальные SOPS-секреты → Secret `<fullname>-<key>-secret` | `{}` |
| `useGlobalEnvs` | Подключить глобальный ConfigMap | `false` |
| `useGlobalSecrets` | Подключить глобальный Secret | `false` |
| `useGlobalExternalSecrets` | Подключить глобальный ExternalSecret | `false` |
| `externalSecrets` | Локальный ExternalSecret компонента | `data: []` |
| `service` | Конфигурация Service (`type`, `port`, `portName`, `protocol`) | `{}` |
| `useGlobalSidecars` | Ключи глобальных sidecar'ов через запятую | `""` |
| `sidecars` | Локальные sidecar-контейнеры | `[]` |
| `initContainers` | Init-контейнеры | `[]` |
| `extraVolumes` | Дополнительные volumes компонента (merged с global.extraVolumes) | `[]` |
| `extraVolumeMounts` | Дополнительные volumeMounts основного контейнера (merged с global.extraVolumeMounts) | `[]` |
| `livenessProbe` / `readinessProbe` / `startupProbe` | Пробы | `{}` |
| `deploymentAnnotations` | Аннотации Deployment (напр. reloader) | `{}` |
| `annotations` | Аннотации пода | `{}` |

#### Resources - защитное правило

```yaml
resources: {}       # → requests = limits = {cpu: 50m, memory: 64Mi}

resources:
  requests:         # → только requests, limits не рендерятся
    cpu: 200m

resources:
  requests:
    cpu: 200m
  limits:           # → оба блока рендерятся как есть
    memory: 512Mi
```

---

### Sidecar контейнеры

Глобальные sidecar'ы описываются в `global.sidecars` как именованный словарь и инжектируются в компонент через `useGlobalSidecars`.

```yaml
global:
  sidecars:
    metrics-exporter:
      image:
        repository: prom/statsd-exporter
        tag: "v0.26.0"
      service:
        portName: metrics
        port: 9102
        protocol: TCP
      useGlobalEnvs: false
      useGlobalSecrets: false
      useGlobalExternalSecrets: false

components:
  fpm:
    # Инжектировать один или несколько глобальных sidecar'ов
    useGlobalSidecars: "metrics-exporter"
    # useGlobalSidecars: "metrics-exporter,cloudsql-proxy"

    # Локальные sidecar'ы компонента
    # По умолчанию НЕ наследуют envFrom компонента
    sidecars:
      - name: cloudsql-proxy
        image:
          repository: gcr.io/cloud-sql-connectors/cloud-sql-proxy
          tag: "2.0"
        useComponentEnvs: false   # default
```

Порты sidecar'ов автоматически добавляются в Service компонента.

---

### Init контейнеры

```yaml
components:
  fpm:
    initContainers:
      - name: wait-for-db
        image:
          repository: busybox
          tag: "1.36"
        command: ["sh", "-c", "until nc -z db 5432; do sleep 2; done"]
        useComponentEnvs: true   # наследовать envFrom компонента (default: true)
```

Init-контейнеры по умолчанию **наследуют** `envFrom` родительского компонента (`useComponentEnvs: true`). Отключается через `useComponentEnvs: false`.

---

### Ingress

Каждый ключ в `ingress` генерирует отдельный ресурс Ingress.  
По умолчанию backend - `<fullname>-web`, переопределяется через `serviceName` на уровне пути.

```yaml
ingress:
  public:
    enabled: true
    ingressClassName: nginx
    annotations:
      nginx.ingress.kubernetes.io/proxy-body-size: "50m"
    tls:
      - secretName: myapp-tls
        hosts:
          - myapp.example.com
    rules:
      - host: myapp.example.com
        paths:
          - path: /
            pathType: Prefix
            servicePort: 8080
```

---

### Gateway API

Каждый ключ в `gateway` генерирует отдельный маршрут Gateway API.  
`apiVersion` определяется автоматически по `kind`.

| kind | apiVersion |
| --- | --- |
| `HTTPRoute` | `gateway.networking.k8s.io/v1` |
| `GRPCRoute` | `gateway.networking.k8s.io/v1` |
| `TCPRoute` | `gateway.networking.k8s.io/v1alpha2` |
| `TLSRoute` | `gateway.networking.k8s.io/v1alpha2` |
| `UDPRoute` | `gateway.networking.k8s.io/v1alpha2` |

```yaml
gateway:
  public:
    enabled: true
    kind: HTTPRoute
    parentRef:
      name: envoy-gateway
      namespace: infra
    hostnames:
      - myapp.example.com
    rules:
      - matches:
          - path:
              type: PathPrefix
              value: /
        backendRefs:
          - name: ""     # defaults to <fullname>-web
            port: 8080
```

> Gateway ресурс (`kind: Gateway`) является инфраструктурным и создаётся отдельно - чарт генерирует только маршруты.

---

### Persistent Volume Claims

PVC описываются списком в `persistent[]`.  
Если указан `target` - PVC автоматически монтируется в соответствующий Deployment.  
`target` поддерживает несколько ключей через запятую - при этом `accessMode: ReadWriteMany` обязателен.

```yaml
persistent:
  - name: laravel-storage
    target: fpm
    storageClass: standard
    accessMode: ReadWriteOnce
    size: 10Gi
    volumeMountPath: /var/www/app/storage

  - name: shared-storage
    target: "fpm,websocket"      # мультитаргет
    accessMode: ReadWriteMany    # обязательно
    storageClass: standard
    size: 5Gi
    volumeMountPath: /var/www/app/shared

  - name: existing-vol
    existingClaim: my-pvc        # требует target + volumeMountPath
    target: fpm
    volumeMountPath: /var/www/app/storage
```

---

### Migrations

Job запускается как Helm-хук `pre-upgrade,pre-install`.

```yaml
migrations:
  enabled: true
  command: ["php", "artisan"]
  args: ["migrate", "--force"]
  useGlobalEnvs: true
  useGlobalSecrets: true
```

#### Helm hooks vs ArgoCD

По умолчанию чарт автоматически добавляет стандартные Helm-хук аннотации.  
Если блок `annotations` **не пустой** - предопределённые хуки **отключаются**:

```yaml
# Helm hooks (default, annotations: {})
helm.sh/hook: pre-upgrade,pre-install
helm.sh/hook-weight: "-5"
helm.sh/hook-delete-policy: before-hook-creation,hook-succeeded

# ArgoCD (annotations non-empty → Helm hooks suppressed)
migrations:
  annotations:
    argocd.argoproj.io/hook: PreSync
    argocd.argoproj.io/sync-wave: "-1"
```

#### Зависимости джобы

ConfigMap, Secret и ExternalSecret создаются шаблоном `migration-deps.yaml` с теми же хук-аннотациями и весом `-5` относительно джобы.  
Имена ресурсов получают суффикс `-migrations-dep` и удаляются вместе с джобой.

---

### CronJobs

```yaml
cronjobs:
  scheduler:
    enabled: true
    schedule: "* * * * *"
    command: ["php", "artisan"]
    args: ["schedule:run", "--no-interaction"]
    concurrencyPolicy: Forbid
    ttlSecondsAfterFinished: 3600
    useGlobalEnvs: true
    useGlobalSecrets: true
```

| Параметр | Описание |
| --- | --- |
| `schedule` | Cron-расписание |
| `concurrencyPolicy` | `Allow` / `Forbid` / `Replace` |
| `ttlSecondsAfterFinished` | TTL после завершения джобы |
| `startingDeadlineSeconds` | Дедлайн запуска |
| `backoffLimit` | Количество повторных попыток |
| `successfulJobsHistoryLimit` | История успешных запусков |
| `failedJobsHistoryLimit` | История неудачных запусков |
| `activeDeadlineSeconds` | Максимальное время выполнения |

---

### Cilium Network Policy

Создаёт ресурс `CiliumNetworkPolicy` для управления трафиком на уровне endpoint'ов.

```yaml
ciliumNetworkPolicy:
  enabled: true
  allowExternal: false
  allowTrafficLabel: "cilium.defaults.traffic/allow: \"true\""
  allowLabeledFromNamespaces:
    - monitoring
    - ingress-nginx
  egressProfile: world
  extraEgress:
    - toEndpoints:
        - matchLabels:
            io.kubernetes.pod.namespace: kube-system
            k8s-app: kube-dns
      toPorts:
        - ports:
            - port: "53"
              protocol: UDP
          rules:
            dns:
              - matchPattern: "*"
```

| Параметр | Описание |
| --- | --- |
| `allowExternal` | Разрешить входящий трафик из любого источника |
| `allowTrafficLabel` | Лейбл пода-отправителя для white-list трафика |
| `allowLabeledFromNamespaces` | Неймспейсы откуда разрешён трафик с `allowTrafficLabel` |
| `egressProfile` | `none` / `world` / `all` |
| `ingressNSMatchName` | Разрешить ingress из конкретных неймспейсов |
| `ingressPodMatchLabels` | Разрешить ingress от подов с конкретными лейблами |
| `extraIngress` | Дополнительные ingress-правила |
| `extraEgress` | Дополнительные egress-правила |

> При `allowExternal: false` трафик внутри своего неймспейса разрешён по умолчанию - поды одного неймспейса всегда могут общаться между собой.

---

### Service Account

```yaml
serviceAccount:
  create: false   # создавать ли ServiceAccount
  name: ""        # имя; если пусто - <fullname>
  annotations: {}
```

---

## Secrets

### SOPS

```yaml
global:
  secrets:
    DB_PASSWORD: "ENC[AES256_GCM,data:...,tag:...,type:str]"
```

```bash
helm secrets enc values.yaml
helm secrets upgrade --install myapp ./universal-app -f values.yaml
```

Секреты рендерятся в `stringData` - Kubernetes конвертирует в base64 при сохранении в etcd.

### External Secrets Operator

Поддерживает два провайдера: **Vault** и **Yandex Cloud Lockbox**.  
`SecretStore` / `ClusterSecretStore` создаётся отдельно.

```yaml
global:
  externalSecrets:
    apiVersion: "external-secrets.io/v1beta1"  # v1 для ESO >= 1.0
    provider: vault                            # vault | lockbox
    secretStoreName: "vault-backend"
    secretStoreKind: "ClusterSecretStore"
    path: "myapp/prod"      # Vault: путь до объекта KV
    keyUUID: ""             # Lockbox: UUID секрета
    data:
      - secretKey: DB_PASSWORD
        # нет remoteRef → key=path/keyUUID, property=secretKey

      - secretKey: DB_PASSWORD
        remoteRef:
          property: postgres_password   # переопределить field, path/keyUUID не меняется

      - secretKey: API_KEY
        remoteRef:
          key: myapp/other              # переопределить путь, property=secretKey

      - secretKey: API_KEY_2
        remoteRef:
          key: myapp/other              # переопределить путь и field
          property: api_key
```

> `apiVersion` настраивается явно - `external-secrets.io/v1beta1` для ESO < 1.0, `external-secrets.io/v1` для ESO >= 1.0.  
> `remoteRef.key` указывается относительно mount point SecretStore.

Для подключения глобальных секретов в компонент:

```yaml
components:
  fpm:
    useGlobalExternalSecrets: true
```

---

## Отладка

```bash
# Полный рендер
helm template myapp ./universal-app -f values.yaml

# Конкретный шаблон
helm template myapp ./universal-app -f values.yaml \
  --show-only templates/deployment.yaml

# С включением компонента через --set
helm template myapp ./universal-app \
  --set components.fpm-example.enabled=true \
  --show-only templates/deployment.yaml

# Lint
helm lint ./universal-app -f values.yaml

# Dry-run против кластера
helm upgrade --install myapp ./universal-app \
  --dry-run -f values.yaml
```
