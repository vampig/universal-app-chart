# universal-app Helm Chart

<!-- markdownlint-disable MD033 -->
<div align="center">
  <img src="./icon.png" alt="universal-app-chart icon" width="256" />
</div>
<!-- markdownlint-enable MD033 -->

> ![RU flag](https://flagcdn.com/24x18/ru.png) [Русская версия](README_ru.md)

Universal Helm chart for multi-component applications (Laravel framework, FastAPI, Web, Workers).
Built on the **values reference** principle - `values.yaml` is the single point of configuration.

---

## Contents

- [universal-app Helm Chart](#universal-app-helm-chart)
  - [Contents](#contents)
  - [Requirements](#requirements)
  - [Installation](#installation)
  - [Architecture](#architecture)
    - [Value precedence](#value-precedence)
  - [Configuration](#configuration)
    - [Global](#global)
    - [Components](#components)
      - [Resources - safety rule](#resources---safety-rule)
    - [Sidecar containers](#sidecar-containers)
    - [Init containers](#init-containers)
    - [Ingress](#ingress)
    - [Gateway API](#gateway-api)
    - [Persistent Volume Claims](#persistent-volume-claims)
    - [Migrations](#migrations)
      - [Helm hooks vs ArgoCD](#helm-hooks-vs-argocd)
      - [Job dependencies](#job-dependencies)
    - [CronJobs](#cronjobs)
    - [Cilium Network Policy](#cilium-network-policy)
    - [Service Account](#service-account)
  - [Secrets](#secrets)
    - [SOPS](#sops)
    - [External Secrets Operator](#external-secrets-operator)
  - [Debugging](#debugging)

---

## Requirements

| Dependency | Version |
| --- | --- |
| Helm | >= 3.0 |
| Kubernetes | >= 1.24 |
| External Secrets Operator | >= 0.9 (optional) |
| helm-secrets + SOPS | any (optional) |
| Cilium | >= 1.13 (optional) |
| Gateway API CRDs | >= 1.0 (optional) |

---

## Installation

```bash
# Basic install
helm install myapp ./universal-app -f values.yaml

# With SOPS encryption
helm secrets install myapp ./universal-app -f values.yaml

# Dry-run
helm template myapp ./universal-app -f values.yaml --debug
```

---

## Architecture

The chart generates resources dynamically based on maps in `values.yaml`.
Adding a new component or job doesn't require any template changes - just add a new key.

```tree
values.yaml
├── global.*               → global defaults, inherited by all components
├── global.sidecars.<key>  → named global sidecar containers
├── components.<key>       → Deployment + Service per key
├── ingress.<key>          → Ingress per key
├── gateway.<key>          → Gateway API route per key
├── persistent[]           → PersistentVolumeClaim, mounted via target: <key>
├── migrations             → Helm/ArgoCD hook Job
├── cronjobs.<key>         → CronJob per key
├── ciliumNetworkPolicy    → CiliumNetworkPolicy
└── serviceAccount         → ServiceAccount
```

### Value precedence

```text
component.nodeSelector > global.nodeSelector
component.image        > global.image
component.hostAliases  > global.hostAliases
component.externalSecrets.* > global.externalSecrets.*
...
```

---

## Configuration

### Global

| Parameter | Description | Default |
| --- | --- | --- |
| `global.nameOverride` | Override the chart name | `""` |
| `global.fullnameOverride` | Override the full release name | `""` |
| `global.image.repository` | Full image path including the name | `""` |
| `global.image.tag` | Image tag | `latest` |
| `global.image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `global.registryCreds` | List of imagePullSecrets | `[]` |
| `global.updateStrategy` | Default update strategy | `RollingUpdate` |
| `global.nodeSelector` | Node selector | `{}` |
| `global.tolerations` | Tolerations | `[]` |
| `global.affinity` | Affinity rules | `{}` |
| `global.hostAliases` | /etc/hosts entries for all pods | `[]` |
| `global.podSecurityContext` | Pod-level SecurityContext | `{}` |
| `global.securityContext` | Container-level SecurityContext | `{}` |
| `global.sidecars` | Named global sidecar containers | `{}` |
| `global.extraPodLabels` | Extra labels for all pods | `{}` |
| `global.extraLabels` | Extra labels for all resources | `{}` |
| `global.extraAnnotations` | Extra annotations for all resources | `{}` |
| `global.extraDeploymentAnnotations` | Annotations for all Deployments | `{}` |
| `global.extraVolumes` | Extra volumes for all pods | `[]` |
| `global.extraVolumeMounts` | Extra volumeMounts for all containers | `[]` |
| `global.envs` | ENV variables → global ConfigMap | `{}` |
| `global.secrets` | SOPS-encrypted secrets → global Secret | `{}` |
| `global.externalSecrets` | Vault / YC Lockbox + ESO settings | see below |

---

### Components

Each key in `components` generates a separate **Deployment + Service**.
The key becomes the resource name suffix: `<fullname>-<key>`.

```yaml
components:
  fpm:     # → myapp-universal-app-fpm
  web:     # → myapp-universal-app-web
  worker:  # → myapp-universal-app-worker
  horizon: # → myapp-universal-app-horizon  (just add a key)
```

All components are **disabled by default**.

| Parameter | Description | Default |
| --- | --- | --- |
| `enabled` | Enable the component | `false` |
| `replicaCount` | Number of replicas (ignored if HPA is enabled) | `1` |
| `image` | Component image (falls back to `global.image`) | `{}` |
| `command` / `args` | Override entrypoint and arguments | `[]` |
| `updateStrategy` | Update strategy (falls back to `global.updateStrategy`) | `{}` |
| `terminationGracePeriod` | Pod's `terminationGracePeriodSeconds` | `""` |
| `resources` | Resource requests and limits (empty block → minimums) | `{}` |
| `autoscaling` | HPA - CPU / Memory utilization | `enabled: false` |
| `pdb` | PodDisruptionBudget - `minAvailable` or `maxUnavailable` | `enabled: false` |
| `nodeSelector` / `tolerations` / `affinity` | Node placement (falls back to global) | `{}` / `[]` / `{}` |
| `hostAliases` | Overrides `global.hostAliases` if non-empty | `[]` |
| `podSecurityContext` / `securityContext` | Security contexts (falls back to global) | `{}` |
| `envs` | Local ENV → ConfigMap `<fullname>-<key>-env` | `{}` |
| `secrets` | Local SOPS secrets → Secret `<fullname>-<key>-secret` | `{}` |
| `useGlobalEnvs` | Attach the global ConfigMap | `false` |
| `useGlobalSecrets` | Attach the global Secret | `false` |
| `useGlobalExternalSecrets` | Attach the global ExternalSecret | `false` |
| `externalSecrets` | Component's local ExternalSecret | `data: []` |
| `service` | Service configuration (`type`, `port`, `portName`, `protocol`) | `{}` |
| `useGlobalSidecars` | Comma-separated global sidecar keys | `""` |
| `sidecars` | Local sidecar containers | `[]` |
| `initContainers` | Init containers | `[]` |
| `extraVolumes` | Extra component volumes (merged with global.extraVolumes) | `[]` |
| `extraVolumeMounts` | Extra volumeMounts for the main container (merged with global.extraVolumeMounts) | `[]` |
| `livenessProbe` / `readinessProbe` / `startupProbe` | Probes | `{}` |
| `deploymentAnnotations` | Deployment annotations (e.g. reloader) | `{}` |
| `annotations` | Pod annotations | `{}` |

#### Resources - safety rule

```yaml
resources: {}       # → requests = limits = {cpu: 50m, memory: 64Mi}

resources:
  requests:         # → only requests are set, limits are not rendered
    cpu: 200m

resources:
  requests:
    cpu: 200m
  limits:           # → both blocks are rendered as-is
    memory: 512Mi
```

---

### Sidecar containers

Global sidecars are defined in `global.sidecars` as a named map and injected into a component via `useGlobalSidecars`.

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
    # Inject one or more global sidecars
    useGlobalSidecars: "metrics-exporter"
    # useGlobalSidecars: "metrics-exporter,cloudsql-proxy"

    # Component's local sidecars
    # By default do NOT inherit the component's envFrom
    sidecars:
      - name: cloudsql-proxy
        image:
          repository: gcr.io/cloud-sql-connectors/cloud-sql-proxy
          tag: "2.0"
        useComponentEnvs: false   # default
```

Sidecar ports are automatically added to the component's Service.

---

### Init containers

```yaml
components:
  fpm:
    initContainers:
      - name: wait-for-db
        image:
          repository: busybox
          tag: "1.36"
        command: ["sh", "-c", "until nc -z db 5432; do sleep 2; done"]
        useComponentEnvs: true   # inherit the component's envFrom (default: true)
```

Init containers **inherit** the parent component's `envFrom` by default (`useComponentEnvs: true`). Disable via `useComponentEnvs: false`.

---

### Ingress

Each key in `ingress` generates a separate Ingress resource.
The default backend is `<fullname>-web`, overridable via `serviceName` at the path level.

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

Each key in `gateway` generates a separate Gateway API route.
`apiVersion` is resolved automatically based on `kind`.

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

> The Gateway resource itself (`kind: Gateway`) is infrastructure-level and created separately - the chart only generates routes.

---

### Persistent Volume Claims

PVCs are defined as a list in `persistent[]`.
If `target` is set, the PVC is automatically mounted into the corresponding Deployment.
`target` supports multiple comma-separated keys - in that case `accessMode: ReadWriteMany` is required.

```yaml
persistent:
  - name: laravel-storage
    target: fpm
    storageClass: standard
    accessMode: ReadWriteOnce
    size: 10Gi
    volumeMountPath: /var/www/app/storage

  - name: shared-storage
    target: "fpm,websocket"      # multi-target
    accessMode: ReadWriteMany    # required
    storageClass: standard
    size: 5Gi
    volumeMountPath: /var/www/app/shared

  - name: existing-vol
    existingClaim: my-pvc        # requires target + volumeMountPath
    target: fpm
    volumeMountPath: /var/www/app/storage
```

---

### Migrations

The Job runs as a `pre-upgrade,pre-install` Helm hook.

```yaml
migrations:
  enabled: true
  command: ["php", "artisan"]
  args: ["migrate", "--force"]
  useGlobalEnvs: true
  useGlobalSecrets: true
```

#### Helm hooks vs ArgoCD

By default, the chart automatically adds standard Helm hook annotations.
If the `annotations` block is **non-empty**, the predefined hooks are **suppressed**:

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

#### Job dependencies

ConfigMap, Secret, and ExternalSecret are created by the `migration-deps.yaml` template with the same hook annotations and a weight of `-5` relative to the job.
Resource names get a `-migrations-dep` suffix and are deleted together with the job.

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

| Parameter | Description |
| --- | --- |
| `schedule` | Cron schedule |
| `concurrencyPolicy` | `Allow` / `Forbid` / `Replace` |
| `ttlSecondsAfterFinished` | TTL after job completion |
| `startingDeadlineSeconds` | Start deadline |
| `backoffLimit` | Number of retries |
| `successfulJobsHistoryLimit` | History of successful runs |
| `failedJobsHistoryLimit` | History of failed runs |
| `activeDeadlineSeconds` | Maximum execution time |

---

### Cilium Network Policy

Creates a `CiliumNetworkPolicy` resource for traffic control at the endpoint level.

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

| Parameter | Description |
| --- | --- |
| `allowExternal` | Allow inbound traffic from any source |
| `allowTrafficLabel` | Sender pod label used for the traffic allow-list |
| `allowLabeledFromNamespaces` | Namespaces from which traffic with `allowTrafficLabel` is allowed |
| `egressProfile` | `none` / `world` / `all` |
| `ingressNSMatchName` | Allow ingress from specific namespaces |
| `ingressPodMatchLabels` | Allow ingress from pods with specific labels |
| `extraIngress` | Additional ingress rules |
| `extraEgress` | Additional egress rules |

> When `allowExternal: false`, traffic within the same namespace is allowed by default - pods in the same namespace can always communicate with each other.

---

### Service Account

```yaml
serviceAccount:
  create: false   # whether to create a ServiceAccount
  name: ""        # name; if empty - <fullname>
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

Secrets are rendered into `stringData` - Kubernetes converts them to base64 when persisting to etcd.

### External Secrets Operator

Supports two providers: **Vault** and **Yandex Cloud Lockbox**.
The `SecretStore` / `ClusterSecretStore` is created separately.

```yaml
global:
  externalSecrets:
    apiVersion: "external-secrets.io/v1beta1"  # v1 for ESO >= 1.0
    provider: vault                            # vault | lockbox
    secretStoreName: "vault-backend"
    secretStoreKind: "ClusterSecretStore"
    path: "myapp/prod"      # Vault: path to the KV object
    keyUUID: ""             # Lockbox: secret UUID
    data:
      - secretKey: DB_PASSWORD
        # no remoteRef → key=path/keyUUID, property=secretKey

      - secretKey: DB_PASSWORD
        remoteRef:
          property: postgres_password   # override the field, path/keyUUID unchanged

      - secretKey: API_KEY
        remoteRef:
          key: myapp/other              # override the path, property=secretKey

      - secretKey: API_KEY_2
        remoteRef:
          key: myapp/other              # override both the path and the field
          property: api_key
```

> `apiVersion` is configured explicitly - `external-secrets.io/v1beta1` for ESO < 1.0, `external-secrets.io/v1` for ESO >= 1.0.
> `remoteRef.key` is specified relative to the SecretStore mount point.

To attach global secrets to a component:

```yaml
components:
  fpm:
    useGlobalExternalSecrets: true
```

---

## Debugging

```bash
# Full render
helm template myapp ./universal-app -f values.yaml

# A specific template
helm template myapp ./universal-app -f values.yaml \
  --show-only templates/deployment.yaml

# Enable a component via --set
helm template myapp ./universal-app \
  --set components.fpm-example.enabled=true \
  --show-only templates/deployment.yaml

# Lint
helm lint ./universal-app -f values.yaml

# Dry-run against the cluster
helm upgrade --install myapp ./universal-app \
  --dry-run -f values.yaml
```

---

## TODO

- Implement templating for the vanilla Gateway API's `ListenerSet`.
- Implement templating for Envoy Gateway CRD's such as `SecurityPolicy`, `BackendTrafficPolicy`.
