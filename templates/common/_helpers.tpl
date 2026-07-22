{{/*
=================================================================
_helpers.tpl
=================================================================
*/}}

{{/* -- Naming --------------------------------------------------- */}}

{{- define "universal-app.name" -}}
{{- default .Chart.Name .Values.global.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{- define "universal-app.fullname" -}}
{{- if .Values.global.fullnameOverride }}
  {{- .Values.global.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
  {{- $name := default .Chart.Name .Values.global.nameOverride }}
  {{- if contains $name .Release.Name }}
    {{- .Release.Name | trunc 63 | trimSuffix "-" }}
  {{- else }}
    {{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
  {{- end }}
{{- end }}
{{- end }}

{{/* Component-scoped fullname: <fullname>-<key> */}}
{{- define "universal-app.componentName" -}}
{{- printf "%s-%s" (include "universal-app.fullname" .root) .key | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/* Chart label */}}
{{- define "universal-app.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/* -- Common labels (metadata.labels) -------------------------- */}}
{{- define "universal-app.labels" -}}
helm.sh/chart: {{ include "universal-app.chart" .root }}
{{ include "universal-app.selectorLabels" . }}
{{- if .root.Chart.AppVersion }}
app.kubernetes.io/version: {{ .root.Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .root.Release.Service }}
{{- with .root.Values.global.extraLabels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/* Selector labels. Called with (dict "root" $ "key" $key) */}}
{{- define "universal-app.selectorLabels" -}}
app.kubernetes.io/name: {{ include "universal-app.name" .root }}
app.kubernetes.io/instance: {{ .root.Release.Name }}
app.kubernetes.io/component: {{ .key }}
{{- end }}

{{/* -- fullAnnotations helper ------------------------------------ */}}
{{/* Merges: resource-local annotations + global.extraAnnotations  */}}
{{- define "universal-app.fullAnnotations" -}}
{{- $merged := merge (default dict .local) (default dict .root.Values.global.extraAnnotations) }}
{{- if $merged }}
{{- toYaml $merged }}
{{- end }}
{{- end }}

{{/* -- Image resolution -----------------------------------------
  Reads from:
    component.image.repository / component.image.tag
    falls back to:
    global.image.repository / global.image.tag
  repository includes the full path with image name, e.g.:
    registry.example.com/myapp/fpm
*/}}
{{- define "universal-app.image" -}}
{{- $repo := coalesce (dig "image" "repository" "" .cfg) .root.Values.global.image.repository }}
{{- $tag  := coalesce (dig "image" "tag"        "" .cfg) .root.Values.global.image.tag | default "latest" }}
{{- printf "%s:%s" $repo $tag }}
{{- end }}

{{/* -- imagePullPolicy resolution -------------------------------- */}}
{{- define "universal-app.pullPolicy" -}}
{{- coalesce (dig "image" "pullPolicy" "" .cfg) .root.Values.global.image.pullPolicy | default "IfNotPresent" }}
{{- end }}

{{/* -- imagePullSecrets ------------------------------------------- */}}
{{- define "universal-app.imagePullSecrets" -}}
{{- with .Values.global.registryCreds }}
imagePullSecrets:
{{- toYaml . | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- Resource defaults ----------------------------------------
  Safety rule:
  - empty block           → both requests and limits = minimums
  - only requests defined → only requests rendered
  - only limits defined   → only limits rendered
  - both defined          → rendered as-is
*/}}
{{- define "universal-app.resources" -}}
{{- $defaults := dict "cpu" "50m" "memory" "64Mi" }}
{{- $r := default dict .resources }}
{{- $hasReq := hasKey $r "requests" }}
{{- $hasLim := hasKey $r "limits" }}
{{- if and (not $hasReq) (not $hasLim) }}
resources:
  requests:
    cpu: {{ $defaults.cpu }}
    memory: {{ $defaults.memory }}
  limits:
    cpu: {{ $defaults.cpu }}
    memory: {{ $defaults.memory }}
{{- else }}
resources:
  {{- if $hasReq }}
  requests:
    {{- toYaml $r.requests | nindent 4 }}
  {{- end }}
  {{- if $hasLim }}
  limits:
    {{- toYaml $r.limits | nindent 4 }}
  {{- end }}
{{- end }}
{{- end }}

{{/* -- updateStrategy -------------------------------------------- */}}
{{- define "universal-app.updateStrategy" -}}
{{- $s := coalesce .cfg.updateStrategy .root.Values.global.updateStrategy }}
{{- if $s }}
strategy:
  {{- toYaml $s | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- nodeSelector ----------------------------------------------- */}}
{{- define "universal-app.nodeSelector" -}}
{{- $ns := coalesce .cfg.nodeSelector .root.Values.global.nodeSelector }}
{{- if $ns }}
nodeSelector:
  {{- toYaml $ns | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- tolerations ----------------------------------------------- */}}
{{- define "universal-app.tolerations" -}}
{{- $t := coalesce .cfg.tolerations .root.Values.global.tolerations }}
{{- if $t }}
tolerations:
  {{- toYaml $t | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- affinity --------------------------------------------------- */}}
{{- define "universal-app.affinity" -}}
{{- $a := coalesce .cfg.affinity .root.Values.global.affinity }}
{{- if $a }}
affinity:
  {{- toYaml $a | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- hostAliases ------------------------------------------------ */}}
{{/* Priority: component.hostAliases (if non-empty) > global.hostAliases */}}
{{- define "universal-app.hostAliases" -}}
{{- $aliases := .root.Values.global.hostAliases }}
{{- if and .cfg .cfg.hostAliases }}
  {{- $aliases = .cfg.hostAliases }}
{{- end }}
{{- if $aliases }}
hostAliases:
  {{- toYaml $aliases | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- podSecurityContext ----------------------------------------- */}}
{{- define "universal-app.podSecurityContext" -}}
{{- $sc := coalesce .cfg.podSecurityContext .root.Values.global.podSecurityContext }}
{{- if $sc }}
securityContext:
  {{- toYaml $sc | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- container securityContext --------------------------------- */}}
{{- define "universal-app.securityContext" -}}
{{- $sc := coalesce .cfg.securityContext .root.Values.global.securityContext }}
{{- if $sc }}
securityContext:
  {{- toYaml $sc | nindent 2 }}
{{- end }}
{{- end }}

{{/* -- Service account name --------------------------------------- */}}
{{- define "universal-app.serviceAccountName" -}}
{{- if .Values.serviceAccount.create }}
  {{- default (include "universal-app.fullname" .) .Values.serviceAccount.name }}
{{- else }}
  {{- default "default" .Values.serviceAccount.name }}
{{- end }}
{{- end }}

{{/* -- Env sources builder --------------------------------------
  Builds envFrom list for a component / job config block.
  Injects (in order):
    1. global ConfigMap           (useGlobalEnvs: true)
    2. global Secret / SOPS       (useGlobalSecrets: true)
    3. global ExternalSecret      (useGlobalExternalSecrets: true + data present)
    4. component-local ConfigMap  (cfg.envs non-empty)
    5. component-local Secret     (cfg.secrets non-empty)
    6. component-local ESO Secret (cfg.externalSecrets.data non-empty)

  When key == "migrations": all resource names get "-migrations-dep" suffix
  to reference hook-scoped copies created by migration-deps.yaml,
  which are separate from the main resources and deleted after the hook.
*/}}
{{- define "universal-app.envFrom" -}}
{{- $root     := .root }}
{{- $cfg      := .cfg }}
{{- $key      := .key }}
{{- $fullname := include "universal-app.fullname" $root }}
{{- $dep      := ternary "-migrations-dep" "" (eq $key "migrations") }}

{{- /* 1. global ConfigMap */ -}}
{{- if and $cfg.useGlobalEnvs $root.Values.global.envs }}
- configMapRef:
    name: {{ $fullname }}-global-env{{ $dep }}
{{- end }}

{{- /* 2. global Secret (SOPS) */ -}}
{{- if and $cfg.useGlobalSecrets $root.Values.global.secrets }}
- secretRef:
    name: {{ $fullname }}-global-secret{{ $dep }}
{{- end }}

{{- /* 3. global ExternalSecret — triggered by data presence */ -}}
{{- if and $cfg.useGlobalExternalSecrets $root.Values.global.externalSecrets.data }}
- secretRef:
    name: {{ coalesce $root.Values.global.externalSecrets.targetSecretName (printf "%s-global-ext%s" $fullname $dep) }}
{{- end }}

{{- /* 4. component-local ConfigMap */ -}}
{{- if $cfg.envs }}
- configMapRef:
    name: {{ $fullname }}-{{ $key }}-env{{ $dep }}
{{- end }}

{{- /* 5. component-local Secret (SOPS) */ -}}
{{- if $cfg.secrets }}
- secretRef:
    name: {{ $fullname }}-{{ $key }}-secret{{ $dep }}
{{- end }}

{{- /* 6. component-local ExternalSecret — triggered by data presence */ -}}
{{- if and $cfg.externalSecrets $cfg.externalSecrets.data }}
- secretRef:
    name: {{ coalesce $cfg.externalSecrets.targetSecretName (printf "%s-%s-ext%s" $fullname $key $dep) }}
{{- end }}
{{- end }}

{{/* -- PVC volumes for a component ------------------------------- */}}
{{- define "universal-app.pvcVolumes" -}}
{{- $root := .root }}
{{- $key  := .key }}
{{- range $root.Values.persistent }}
  {{- $targets := splitList "," (default "" .target) }}
  {{- if has $key $targets }}
- name: {{ .name }}
  persistentVolumeClaim:
    claimName: {{ if .existingClaim }}{{ .existingClaim }}{{ else }}{{ include "universal-app.fullname" $root }}-{{ .name }}{{ end }}
  {{- end }}
{{- end }}
{{- end }}

{{/* -- PVC volumeMounts for a component -------------------------- */}}
{{- define "universal-app.pvcVolumeMounts" -}}
{{- $key := .key }}
{{- range .root.Values.persistent }}
  {{- $targets := splitList "," (default "" .target) }}
  {{- if has $key $targets }}
    {{- if not .volumeMountPath }}
      {{- fail (printf "PVC '%s': volumeMountPath is required when target is set" .name) }}
    {{- end }}
    {{- if and (gt (len $targets) 1) (ne .accessMode "ReadWriteMany") }}
      {{- fail (printf "PVC '%s': multiple targets require accessMode: ReadWriteMany" .name) }}
    {{- end }}
- name: {{ .name }}
  mountPath: {{ .volumeMountPath }}
  {{- if .subPath }}
  subPath: {{ .subPath }}
  {{- end }}
  {{- end }}
{{- end }}
{{- end }}

{{/* -- Pod labels (selector + extra) ------------------------------- */}}
{{- define "universal-app.podLabels" -}}
{{ include "universal-app.selectorLabels" . }}
{{- with .root.Values.global.extraPodLabels }}
{{ toYaml . }}
{{- end }}
{{- with .cfg.labels }}
{{ toYaml . }}
{{- end }}
{{- end }}

{{/* -- Service ports builder ─────────────────────────────────────
  Called with (dict "root" $ "key" $key "cfg" $cfg)
  Collects ports from: main container + global sidecars + local sidecars
*/}}
{{- define "universal-app.servicePorts" -}}
{{- $root := .root }}
{{- $key  := .key }}
{{- $cfg  := .cfg }}
{{- if and $cfg.service $cfg.service.port }}
- name: {{ $cfg.service.portName | default $key }}
  port: {{ $cfg.service.port }}
  targetPort: {{ $cfg.service.port }}
  protocol: {{ $cfg.service.protocol | default "TCP" }}
{{- end }}
{{- if $cfg.useGlobalSidecars }}
{{- range $scKey, $sc := $root.Values.global.sidecars }}
{{- if and (has $scKey (splitList "," $cfg.useGlobalSidecars)) $sc.service $sc.service.port }}
- name: {{ $sc.service.portName | default $scKey }}
  port: {{ $sc.service.port }}
  targetPort: {{ $sc.service.port }}
  protocol: {{ $sc.service.protocol | default "TCP" }}
{{- end }}
{{- end }}
{{- end }}
{{- range $cfg.sidecars }}
{{- if and .service .service.port }}
- name: {{ .service.portName | default .name }}
  port: {{ .service.port }}
  targetPort: {{ .service.port }}
  protocol: {{ .service.protocol | default "TCP" }}
{{- end }}
{{- end }}
{{- end }}