# NOTES.md

Instalar metrics server y hacer que funcione sin tls:

```bash
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Editar el deployment metrics-server de kube-system, añadiendo el siguiente arg:
--kubelet-insecure-tls
```

Instalar Helm:

```bash
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4 | bash
```

Instalar stack de observabilidad:

```bash
# instalar stack de observabilidad
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm install monitoring prometheus-community/kube-prometheus-stack

# crear reglas de entrada en el security group de ec2 con rango de puertos de NodePort (30000-32767)
# editar el Service de grafana a tipo NodePort
# con NodePort, kubernetes abre ese puerto en todos los nodos del clúster, no solo en el worker donde esté corriendo el pod
```

Instalar ArgoCD:

```bash
kubectl create namespace argocd
kubectl apply -n argocd --server-side --force-conflicts -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# editar el servicio a tipo NodePort
```
