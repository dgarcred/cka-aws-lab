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

Los comandos `kubectl` se ejecutan contra el kube-apiserver. Este primero autentica la solicitud y luego la valida. Luego, recupera los datos del clúster etcd y responde con los datos solicitados.

Realmente no es necesario utilizar el kubectl: se puede interactuar directamente con el api-server.

Es el único componente que interactúa directamente con el etcd.

Si se instala el clúster con kubeadm, kube-apiserver se despliega como pods en el namespace kube-system.

Si se instala desde cero, se pueden ver las opciones que se han utilizado a la hora de desplegar el kube-apiserver listando el archivo: `/etc/systemd/system/kube-apiserver.service`. También: `ps -aux | grep kube-apiserver`

Flujo de comunicación a través de kube-apiserver: (ejemplo: creación de un pod)

1. El kube-apiserver crea un Pod sin asignárselo a ningún nodo.
2. El kube-apiserver actualiza la información en el servidor ETCD.
3. El kube-apiserver informa al usuario de que el Pod ha sido creado.
4. El kube-scheduler continuamente observa al kube-apiserver, y se da cuenta de que hay un Pod sin asignar a ningún Nodo.
5. El kube-scheduler identifica el nodo adecuado donde colocar el Pod y se lo dice al kube-apiserver.
6. El kube-apiserver actualiza la información en el ETCD clúster y le pasa la información al Kubelet del nodo elegido por el scheduler.
7. El kubelet crea el pod en el nodo y le dice al container runtime engine (ContainerD, etc.) que despliegue la imagen correspondiente.
8. El kubelet le dice al kube-apiserver que esto se ha realizado con éxito, y este lo guarda en el ETCD clúster.

El kube-apiserver está en el medio de todo: cada cambio que tiene lugar en el clúster pasa por el kube-apiserver.

Responsabilidades del kube-apiserver:

- Autenticación de usuarios y validación de solicitudes.
- Gestionar los datos en el clúster ETCD (listar, actualizar, etc.)

Los demás componentes utilizan al apiserver para crear gestionar recursos en sus respectivas áreas, estos son: scheduler, controller, kubelet.

### Kube Controller Manager

Gestiona varios controladores en el clúster.

Monitoriza continuamente varios componentes dentro del clúster, y trabaja para llevar todo el sistema al estado de funcionamiento deseado.

- **node-controller**: monitoriza continuamente el estado de los nodos y toma acciones cuando lo considera necesario. Utiliza al kube-apiserver para todo esto. Cada 5 segundos analiza el estado de los nodos, y se espera 40 segundos antes de marcar un nodo como Unreachable. Tras esto, espera 5 minutos antes de evictar pods: si tienen replicaset, los creará en los nodos sanos.

- **replication-controller**: monitoriza continuamente el estado de las réplicas de cada ReplicaSet, y se asegura de que siempre estén presentes ese número de pods. Si un pod muere, crea otro.

Cada tipo de objeto en Kubernetes tiene su propio Controller Manager (Deployments, PVCs, etc.), y todos se encuentran dentro del pod `kube-controller-manager`.

Si se instala sin kubeadm, se puede especificar el listado de controllers activos.

Se puede personalizar los timeouts definidos antes:

- node-monitor-period=5s (default) - cada cuanto tiempo se comprueba el estado de los nodos
- node-monitor-grace-period=40s (default) - cuantos segundos esperar antes de marcar el nodo como Unreachable tras detectar que está en NotReady
- pod-eviction-timeout=5m0s (default) - cuanto esperar antes de evictar pods de un nodo unreachable.

Si se instala con kubeadm, se puede ver la configuración utilizada, en el archivo `/etc/kubernetes/manifests/kube-controller-manager.yaml`, y el pod en el namespace kube-system.

Si se instala sin kubeadm, analizar el servicio: `cat /etc/systemd/system/kube-controller-manager.service`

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
