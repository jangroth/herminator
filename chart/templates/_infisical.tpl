{{- define "hermes.infisicalSecret" -}}
{{- $v := .root.Values.infisical -}}
apiVersion: secrets.infisical.com/v1alpha1
kind: InfisicalSecret
metadata:
  name: {{ .name }}
  namespace: {{ .root.Values.namespace }}
  labels:
    app.kubernetes.io/name: hermes
spec:
  syncConfig:
    resyncInterval: {{ $v.resyncInterval }}
  authentication:
    kubernetesAuth:
      identityId: {{ required "infisical.identityId must be set" $v.identityId }}
      autoCreateServiceAccountToken: true
      serviceAccountRef:
        name: infisical-auth
        namespace: {{ .root.Values.namespace }}
      secretsScope:
        projectSlug: {{ $v.projectSlug }}
        envSlug: {{ $v.envSlug }}
        secretsPath: {{ .path }}
  managedKubeSecretReferences:
    - secretName: {{ .name }}
      secretNamespace: {{ .root.Values.namespace }}
      creationPolicy: Owner
  tls:
    caRef:
      secretName: {{ $v.ca.secretName }}
      secretNamespace: {{ $v.ca.secretNamespace }}
      key: {{ $v.ca.key }}
{{- end -}}
