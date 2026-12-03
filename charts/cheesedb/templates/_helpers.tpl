{{/* The full name of a part (server or ui), as its own chart names it. */}}
{{- define "cheesedb.part" -}}
{{- if contains .part .root.Release.Name -}}
{{- .root.Release.Name | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- printf "%s-%s" .root.Release.Name .part | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}
