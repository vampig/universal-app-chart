# Changelog

All notable changes to this chart will be documented in this file.
Format based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

---

## [1.0.5] - 2026-06-25

### Fixed

- `deployment.yaml`: fixed handling of `replicaCount: 0` being passed to `replicas`

---

## [1.0.4] - 2026-06-25

### Fixed

- `_helpers.tpl`: fixed the `universal-app.pvcVolumes` function

---

## [1.0.3] - 2026-04-24

### Changed

- `values.yaml`: updated `CiliumNetworkPolicy` comment - removed mention of the invalid `entity: namespace`
- `README.md`: fixed description of the default `CiliumNetworkPolicy` ingress rule

### Fixed

- `CiliumNetworkPolicy`: replaced invalid `entity: namespace` with correct `fromEndpoints` using matchLabels by namespace

---

## [1.0.2] - 2026-04-23

### Added

- `entity: namespace` added to default `CiliumNetworkPolicy` ingress rules - pods within their own namespace can now communicate without additional rules

### Changed

- `externalsecret.yaml`, `migration-deps.yaml`: unified `remoteRef` logic - all four cases are now covered via `remoteRef` with optional `key` and `property`:
  - no `remoteRef` → `key=path/keyUUID`, `property=secretKey`
  - only `remoteRef.property` → `key=path/keyUUID`, `property=remoteRef.property`
  - only `remoteRef.key` → `key=remoteRef.key`, `property=secretKey`
  - `remoteRef.key` + `remoteRef.property` → both explicitly overridden
- `values.yaml`: updated `externalSecrets.data` examples - all four cases documented
- `values.yaml`: updated `CiliumNetworkPolicy` comment - added mention of the `namespace` entity

---

## [1.0.1] - 2026-04-17

### Added

- Component-level `extraVolumes` and `extraVolumeMounts` - mounted into the main container on top of global ones

### Fixed

- Main container of a component was not receiving local `extraVolumeMounts` - fixed `concat` with `$cfg.extraVolumeMounts`
- Pod volumes did not include local `$cfg.extraVolumes` - fixed `concat` with global ones

---

## [1.0.0] - 2026-04-14

### Added

- Support for named global sidecar containers via `global.sidecars.<key>`
- Injection of global sidecars into a component via `useGlobalSidecars: "key1,key2"`
- Local sidecar containers in components via `components.<key>.sidecars[]`
- Init containers in components via `components.<key>.initContainers[]`
- Init containers inherit component `envFrom` by default (`useComponentEnvs: true`)
- Disableable `envFrom` inheritance for sidecars (`useComponentEnvs: false` by default)
- Sidecar container ports are automatically added to the component's Service
- `universal-app.servicePorts` helper - centralized collection of ports from the main container and all sidecars
- Service is rendered only if at least one port exists
- Component-level `terminationGracePeriodSeconds` support (`terminationGracePeriod`)
- Gateway API: `gateway-api.yaml` template - generates `HTTPRoute`, `GRPCRoute`, `TCPRoute`, `TLSRoute`, `UDPRoute`
- Automatic Gateway API resource `apiVersion` resolution by `kind`
- Yandex Cloud Lockbox support via `provider: lockbox` and `keyUUID` in the `externalSecrets` block
- `global.externalSecrets.apiVersion` - parameterization of the ExternalSecret CRD version
- Multi-target PVC support via comma-separated values in the `target` field, with `ReadWriteMany` validation
- `CiliumNetworkPolicy` - `cilium-policies.yaml` template for managing ingress/egress traffic
- `allowLabeledFromNamespaces` - generic namespace allow-list
- `egressProfile` - egress traffic control profiles (`none` / `world` / `all`)
- Probes (`livenessProbe`, `readinessProbe`, `startupProbe`) for sidecar containers

### Changed

- `service.yaml` reworked: Service is now generated via the `universal-app.servicePorts` helper
- `pvc.yaml`: `target` logic reworked using `splitList` and `has` for multi-target support
- `externalsecret.yaml`: added `lockbox` branch to `remoteRef` rendering
- `migration-deps.yaml`: added support for `provider: lockbox` and `keyUUID`
- Updated `README.md`

### Fixed

- Fixed a panic when the `image:` block is missing from a component's configuration - switched to `dig`
- Fixed rendering of an invalid `mountPath:` when using `existingClaim` without `volumeMountPath`

---

## [0.0.99] - 2026-04-13

### Added

- Added `global.externalSecrets.apiVersion` parameter to override the ESO CRD version

### Changed

- Templated the `apiVersion` value in `externalsecret.yaml` and `migration-deps.yaml`
- Updated `README.md`
- Visual cleanup of comments in templates, aligned to a common style

### Fixed

- Templated the `protocol` parameter in `service.yaml`

---

## [0.0.98] - 2026-04-13

### Added

- Base chart structure: `components`, `ingress`, `persistent`, `migrations`, `cronjobs`
- Dynamic generation of Deployment + Service via `range` over `components.<key>`
- Dynamic generation of Ingress via `range` over `ingress.<key>`
- Global `global` block inherited by all components and jobs
- Value precedence: component > global for image, nodeSelector, tolerations, affinity, hostAliases, securityContext
- SOPS encryption support via `global.secrets` and `components.<key>.secrets`
- External Secrets Operator (Vault) support via `global.externalSecrets` and `components.<key>.externalSecrets`
- Path-based Vault KV resolution: shared path to the object + `property` for the field
- Helm hook Job for migrations (`pre-upgrade`, `pre-install`) with configurable weight and delete policy
- Suppression of Helm hooks when custom annotations are present (ArgoCD support)
- `migration-deps.yaml` template - pre-creates ConfigMap/Secret/ExternalSecret with hook annotations before the migrations job runs
- `-migrations-dep` suffix for migration job dependency resources
- HPA (`autoscaling/v2`) with CPU and Memory metrics support
- PodDisruptionBudget with `minAvailable` and `maxUnavailable` support
- PVC with automatic mounting into a component via `target: <key>`
- `existingClaim` support with validation of required `target` and `volumeMountPath` fields
- Safety rule for `resources`: empty block → minimal requests = limits
- `universal-app.envFrom` with ordered injection: global ConfigMap → global Secret → global ESO → local ConfigMap → local Secret → local ESO
- ServiceAccount with optional creation
- `global.hostAliases` with component-level override
- `global.extraVolumes` / `extraVolumeMounts` - mounted into all pods
- `global.extraLabels` / `extraAnnotations` / `extraPodLabels` / `extraDeploymentAnnotations`
- `protocol` support in Service (`TCP` / `UDP` / `SCTP`)
- CronJob with `ttlSecondsAfterFinished`, `startingDeadlineSeconds`, `concurrencyPolicy` parameters
- `serviceAccount.create: false` by default
- All components disabled by default (`enabled: false`)
