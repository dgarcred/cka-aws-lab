# Certified Kubernetes Administrator (CKA) with Practice Tests

Apuntes del curso Udemy de Mumshad Mannambeth para el CKA.

## Sección 1 - Notas

Poner aquí notas.

## Sección 2 - Core Concepts

### Cluster Architecture

**Master**: Gestiona el clúster, planifica y monitoriza los nodos.
Componentes:

- etcd cluster.
- kube-apiserver.
- controller manager
- kube-scheduler.

**Worker**: Aloja aplicaciones en forma de contenedores.
Componentes:

- kubelet
- kube-proxy
- container runtime engine

### Docker vs ContainerD

**CRI**: Container Runtime Interface. Las imágenes que ejecuta han de ser OCI.

**OCI**: Open Container Initiative:

- **imagespec**: estándar que especifica cómo una imagen debe ser construida.
- **runtimespec**: estándar que especifica cómo una container runtime ha de ser desarrollada.

**ContainerD** es compatible con OCI. Kubernetes ya no soporta Docker como container runtime por sí solo.

ContainerD es una separación del proyecto de Docker y es parte de CNCF. Se puede instalar solo como CRI. Era una parte del stack de Docker, y como era compatible con CRI, Kubernetes se interesó en mantener solo esta parte, no le interesa el resto del stack de Docker.

**crictl** - CLI para container runtimes compatibles con CRI (OCI). Se instala de forma separada al container runtime y se utiliza para **inspeccionar y debuggear container runtimes** (containerD, etc.). También puede listar pods.

Si hay configurados varios container runtimes, hay que especificarle a crictl a cuál tiene que apuntar.

### ETCD

ETCD es un almacenamiento key-value distrbuido y fiable. Almacena toda la información relativa a los objetos del clúster: nodos, pods, configs, secrets, accounts, roles, bindings, etc. Toda la información que se obtiene al ejecutar el comando **kubectl** proviene del servidor ETCD.

Cada cambio que se hace al clúster se actualiza en el ETCD: dicho cambio solo se da por finalizado cuando se registra en el etcd.

El servidor de etcd escucha en el puerto 2379 por defecto.

Se pueden añadir clientes al servidor del etcd, ya sea para almacenar o para extraer información.

Si se instala de forma manual, se descarga el binario se extrae y se ejecuta, y se instala como un servicio.

Si se instala con kubeadm, se instala como pods en el namespace kube-system.

En HA, habrá varios master nodes, por tanto habrá varias instancias de ETCD.

CLI para interactuar con etcd: **etcdctl**, está dentro del pod de etcd en kube-system.

```bash
# Desde un pod etcd de kube-system:
etcdctl snapshot save
etcdctl endpoint health
etcdctl get
etcdctl put
```

### Kube API Server

### Kube Controller Manager

### Kube Scheduler

### Kubelet

### Kube Proxy

### Pods

### ReplicaSets

### Deployments

### Services

### Namespaces

---

## Sección 3 - Scheduling

### Manual Scheduling

### Labels and Selectors

### Taints and Tolerations

### Node Selectors

### Node Affinity

### Resource Requirements

### DaemonSets

### Static Pods

### Priority Classes

### Multiple Schedulers

### Scheduler Profiles

### Admission Controllers

---

## Sección 4 - Logging & Monitoring

### Monitor Cluster Components

### Managing Application Logs

---

## Sección 5 - Application Lifecycle Management

### Rolling Updates and Rollbacks

### Configure Applications

### Scale Applications

### Multi Container Pods

### Init Containers

### Self Healing Applications

### Autoscaling

---

## Sección 6 - Cluster Maintenance

### OS Upgrades

### Kubernetes Releases

### Cluster Upgrade

### Backup and Restore Methods

### ETCDCTL and ETCDUTL

---

## Sección 7 - Security

### Kubernetes Security Primitives

### Authentication

### TLS

### Certificates API

### KubeConfig

### API Groups

### Authorization

### RBAC - Role Based Access Controlls

### Cluster Roles

### Service Accounts

### Image Security

### Security Contexts

### Network Policy

### Kubectx and Kubens

---

## Sección 8 - Storage

### Storage in Docker

### CSI - Container Storage Interface

### Volumes

### Persistent Volumes

### Persistent Volume Claims

### Storage Class

---

## Sección 9 - Networking

### Pre-requisite Switching, Routing, Gateways CNI in Kubernetes

### Pre-requisite DNS

### Pre-requisite CoreDNS

### Pre-requisite Network Namespaces

### Pre-requisite Docker Networking

### Pre-requisite CNI - Container Networking Interface

### Cluster Networking

### Pod Networking

### CNI in Kubernetes

### Service Networking

### DNS in Kubernetes

### CoreDNS in Kubernetes

### Ingress

### Gateway API

---

## Sección 10 - Design and Install a Kubernetes Cluster

### Design a Kubernetes Cluster

### Choosing Kubernetes Infrastructure

### Configure High Availability (HA)

### ETCD in HA

---

## Sección 11 - Install Kubernetes with Kubeadm

### Deployment with Kubeadm

---

## Sección 12 - Helm Basics

### Helm Introduction

### Helm Components

### Helm Charts

### Working with Helm

### Lifecycle Management with Helm

---

## Sección 13 - Kustomize Basics

### Kustomize Problem Statement and Ideology

### Kustomize vs Helm

### Installation/Setup

### The kustomization.yaml file

### Kustomize Output

### Kustomize ApiVersion & Kind

### Managing Directories

### Common Transformers

### Image Transformers

### Patches

### Overlays

### Components

---

## Sección 14 - Troubleshooting

### Application Failure

### Control Plane Failure

### Worker Node Failure

### Network Troubleshooting

---

## Sección 15 - Other Topics

### JSON PATH

---

## Sección 16 - Lightning Labs

---

### Sección 17 - Mock Exams

### Mock Exam 1

### Mock Exam 2

### Mock Exam 3

---

## Sección 18 - Bonus Section

### FAQ and Certification Tips
