{{/*
Chart name (nameOverride-aware, standard helm-create logic).
*/}}
{{- define "helm-umami.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Fully qualified app name (release-scoped, standard helm-create logic).
*/}}
{{- define "helm-umami.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Common labels. The helm.sh/chart value sanitizes SemVer build metadata:
label values may not contain "+", so 1.2.3+abc → 1.2.3_abc.
*/}}
{{- define "helm-umami.labels" -}}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
app.kubernetes.io/name: {{ include "helm-umami.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ include "helm-umami.imageTag" . | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels (stable subset — never include version/chart here).
*/}}
{{- define "helm-umami.selectorLabels" -}}
app.kubernetes.io/name: {{ include "helm-umami.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Image tag: values.image.tag, else Chart.appVersion — the pinned upstream
Umami release.
*/}}
{{- define "helm-umami.imageTag" -}}
{{- .Values.image.tag | default .Chart.AppVersion }}
{{- end }}

{{/*
Full image ref.
*/}}
{{- define "helm-umami.image" -}}
{{- printf "%s/%s:%s" .Values.image.registry .Values.image.repository (include "helm-umami.imageTag" .) }}
{{- end }}

{{/*
Render a values map as container env entries (sorted for stable diffs).
*/}}
{{- define "helm-umami.envMap" -}}
{{- range $key, $value := . }}
- name: {{ $key }}
  value: {{ $value | quote }}
{{- end }}
{{- end }}
