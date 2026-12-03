{{- define "cheesedb-ui.fullname" -}}
{{- if contains .Chart.Name .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name .Chart.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "cheesedb-ui.selectorLabels" -}}
app.kubernetes.io/name: {{ .Chart.Name }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "cheesedb-ui.labels" -}}
{{ include "cheesedb-ui.selectorLabels" . }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ printf "%s-%s" .Chart.Name .Chart.Version }}
{{- end -}}

{{- define "cheesedb-ui.passwordSecret" -}}
{{- .Values.password.existingSecret | default (include "cheesedb-ui.fullname" .) -}}
{{- end -}}

{{- define "cheesedb-ui.image" -}}
{{- $img := printf "%s:%s" .Values.image.repository (.Values.image.tag | default .Chart.AppVersion) -}}
{{- with .Values.image.digest -}}
{{- if not (regexMatch "^sha256:[0-9a-f]{64}$" .) -}}
{{- fail "image.digest must be sha256: followed by 64 lowercase hex characters" -}}
{{- end -}}
{{- $img = printf "%s@%s" $img . -}}
{{- end -}}
{{- $img -}}
{{- end -}}

{{/* Installed by the cheesedb chart, next to the server: server.part is
     the server's part name there ("server"), and its objects are named as
     the server chart names them, from the release and that part name. */}}
{{- define "cheesedb-ui.serverName" -}}
{{- $part := .Values.server.part -}}
{{- if contains $part .Release.Name -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .Release.Name $part | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "cheesedb-ui.serverURL" -}}
{{- if .Values.server.url -}}
{{- .Values.server.url -}}
{{- else if .Values.server.part -}}
{{- printf "https://%s.%s.svc:%v" (include "cheesedb-ui.serverName" .) .Release.Namespace .Values.server.port -}}
{{- else -}}
{{- fail "server.url is required, e.g. https://mem-server.cheesedb.svc:7700" -}}
{{- end -}}
{{- end -}}

{{- define "cheesedb-ui.caSecret" -}}
{{- if .Values.server.caSecret -}}
{{- .Values.server.caSecret -}}
{{- else if .Values.server.part -}}
{{- printf "%s-tls" (include "cheesedb-ui.serverName" .) -}}
{{- else -}}
{{- fail "server.caSecret is required: the server release's TLS Secret, e.g. mem-server-tls" -}}
{{- end -}}
{{- end -}}

{{/* The Secret with the admin token, or "" for none. */}}
{{- define "cheesedb-ui.adminSecret" -}}
{{- if .Values.adminToken.existingSecret -}}
{{- .Values.adminToken.existingSecret -}}
{{- else if and .Values.server.part .Values.adminToken.fromRelease -}}
{{- printf "%s-admin" (include "cheesedb-ui.serverName" .) -}}
{{- end -}}
{{- end -}}
