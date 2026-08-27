# NOTES.md

Para instalar metrics server y hacer que funcione sin tls:
`kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml`
Editar el deployment metrics-server de kube-system, añadiendo el siguiente arg:
`kubelet-insecure-tls`

Para instalar stack de observabilidad:

```bash
# instalar helm
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4 | bash

# instalar stack de observabilidad
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm install monitoring prometheus-community/kube-prometheus-stack

# crear reglas de entrada en el security group con rango de puertos de NodePort (30000-32767)
```
