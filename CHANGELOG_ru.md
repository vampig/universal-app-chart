# Changelog

All notable changes to this chart will be documented in this file.  
Format based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

---

## [1.0.5] - 2026-06-25

### Fixed

- `deployment.yaml`: фикс передачи кол-ва реплик равные 0 в `replicas`

---

## [1.0.4] - 2026-06-25

### Fixed

- `_helpers.tpl`: фикс функкции `universal-app.pvcVolumes`

---

## [1.0.3] - 2026-04-24

### Changed

- `values.yaml`: обновлён комментарий `CiliumNetworkPolicy` - убрано упоминание невалидного `entity: namespace`
- `README.md`: исправлено описание дефолтного ingress правила `CiliumNetworkPolicy`
  
### Fixed

- `CiliumNetworkPolicy`: заменён невалидный `entity: namespace` на корректный `fromEndpoints` с matchLabels по неймспейсу

---

## [1.0.2] - 2026-04-23

### Added

- `entity: namespace` добавлен в дефолтные ingress правила `CiliumNetworkPolicy` - поды внутри своего неймспейса теперь могут общаться между собой без дополнительных правил

### Changed

- `externalsecret.yaml`, `migration-deps.yaml`: логика `remoteRef` унифицирована - все четыре кейса покрыты через `remoteRef` с опциональными `key` и `property`:
  - нет `remoteRef` → `key=path/keyUUID`, `property=secretKey`
  - только `remoteRef.property` → `key=path/keyUUID`, `property=remoteRef.property`
  - только `remoteRef.key` → `key=remoteRef.key`, `property=secretKey`
  - `remoteRef.key` + `remoteRef.property` → оба переопределены явно
- `values.yaml`: обновлены примеры `externalSecrets.data` - все четыре кейса задокументированы
- `values.yaml`: обновлён комментарий `CiliumNetworkPolicy` - добавлено упоминание `namespace` entity

---

## [1.0.1] - 2026-04-17

### Added

- `extraVolumes` и `extraVolumeMounts` на уровне компонента - монтируются в основной контейнер поверх глобальных

### Fixed

- Основной контейнер компонента не получал локальные `extraVolumeMounts` - исправлен `concat` с `$cfg.extraVolumeMounts`
- Volumes пода не включали локальные `$cfg.extraVolumes` - исправлен `concat` с глобальными

---

## [1.0.0] - 2026-04-14

### Added

- Поддержка именованных глобальных sidecar-контейнеров через `global.sidecars.<key>`
- Инжекция глобальных sidecar'ов в компонент через `useGlobalSidecars: "key1,key2"`
- Локальные sidecar-контейнеры в компонентах через `components.<key>.sidecars[]`
- Init-контейнеры в компонентах через `components.<key>.initContainers[]`
- Наследование `envFrom` компонента init-контейнерами по умолчанию (`useComponentEnvs: true`)
- Отключаемое наследование `envFrom` для sidecar'ов (`useComponentEnvs: false` по умолчанию)
- Порты sidecar-контейнеров автоматически добавляются в Service компонента
- Helper `universal-app.servicePorts` - централизованный сбор портов основного контейнера и всех sidecar'ов
- Service рендерится только если есть хотя бы один порт
- Поддержка `terminationGracePeriodSeconds` на уровне компонента (`terminationGracePeriod`)
- Gateway API: шаблон `gateway-api.yaml` - генерация `HTTPRoute`, `GRPCRoute`, `TCPRoute`, `TLSRoute`, `UDPRoute`
- Автоматический резолв `apiVersion` Gateway API ресурса по `kind`
- Поддержка Yandex Cloud Lockbox через `provider: lockbox` и `keyUUID` в блоке `externalSecrets`
- `global.externalSecrets.apiVersion` - параметризация версии CRD ExternalSecret
- Мультитаргет для PVC через запятую в поле `target` с валидацией `ReadWriteMany`
- `CiliumNetworkPolicy` - шаблон `cilium-policies.yaml` с управлением ingress/egress трафиком
- `allowLabeledFromNamespaces` - универсальный white-list неймспейсов
- `egressProfile` - профили управления исходящим трафиком (`none` / `world` / `all`)
- Пробы (`livenessProbe`, `readinessProbe`, `startupProbe`) для sidecar-контейнеров

### Changed

- `service.yaml` переработан: Service генерируется через helper `universal-app.servicePorts`
- `pvc.yaml`: логика `target` переработана через `splitList` и `has` для мультитаргета
- `externalsecret.yaml`: добавлена ветка `lockbox` в рендер `remoteRef`
- `migration-deps.yaml`: добавлена поддержка `provider: lockbox` и `keyUUID`
- Обновлён `README.md`

### Fixed

- Устранена паника при отсутствии блока `image:` в конфигурации компонента - переход на `dig`
- Устранён рендер невалидного `mountPath:` при `existingClaim` без `volumeMountPath`

---

## [0.0.99] - 2026-04-13

### Added

- Добавлен параметр `global.externalSecrets.apiVersion` для переопределения версии CRD ESO

### Changed

- Шаблонизировано значение `apiVersion` в `externalsecret.yaml` и `migration-deps.yaml`
- Обновлён `README.md`
- Визуальная чистка комментариев в шаблонах, приведение к общему стилю

### Fixed

- В `service.yaml` шаблонизирован параметр протокола (`protocol`)

---

## [0.0.98] - 2026-04-13

### Added

- Базовая структура чарта: `components`, `ingress`, `persistent`, `migrations`, `cronjobs`
- Динамическая генерация Deployment + Service через `range` по `components.<key>`
- Динамическая генерация Ingress через `range` по `ingress.<key>`
- Глобальный блок `global` с наследованием всеми компонентами и джобами
- Приоритизация значений: component > global для image, nodeSelector, tolerations, affinity, hostAliases, securityContext
- Поддержка SOPS-шифрования через `global.secrets` и `components.<key>.secrets`
- Поддержка External Secrets Operator (Vault) через `global.externalSecrets` и `components.<key>.externalSecrets`
- `path`-based резолвинг Vault KV: общий путь до объекта + `property` для поля
- Helm hook Job для миграций (`pre-upgrade`, `pre-install`) с настраиваемым весом и политикой удаления
- Подавление Helm-хуков при наличии кастомных аннотаций (поддержка ArgoCD)
- Шаблон `migration-deps.yaml` - предсоздание ConfigMap/Secret/ExternalSecret с хук-аннотациями до запуска джобы миграций
- Суффикс `-migrations-dep` для ресурсов зависимостей джобы
- HPA (`autoscaling/v2`) с поддержкой CPU и Memory метрик
- PodDisruptionBudget с поддержкой `minAvailable` и `maxUnavailable`
- PVC с автомонтированием в компонент по `target: <key>`
- Поддержка `existingClaim` с валидацией обязательных полей `target` и `volumeMountPath`
- Защитное правило для `resources`: пустой блок → минимальные requests = limits
- `universal-app.envFrom` с упорядоченной инъекцией: global ConfigMap → global Secret → global ESO → local ConfigMap → local Secret → local ESO
- ServiceAccount с опциональным созданием
- `global.hostAliases` с переопределением на уровне компонента
- `global.extraVolumes` / `extraVolumeMounts` - монтирование во все поды
- `global.extraLabels` / `extraAnnotations` / `extraPodLabels` / `extraDeploymentAnnotations`
- Поддержка `protocol` в Service (`TCP` / `UDP` / `SCTP`)
- CronJob с параметрами `ttlSecondsAfterFinished`, `startingDeadlineSeconds`, `concurrencyPolicy`
- `serviceAccount.create: false` по умолчанию
- Все компоненты отключены по умолчанию (`enabled: false`)
