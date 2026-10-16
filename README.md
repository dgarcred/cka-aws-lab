# cka-aws-lab

Laboratorio en AWS para preparar la certificación **CKA (Certified Kubernetes Administrator)**.
Levanta un clúster de Kubernetes con **kubeadm** sobre instancias EC2, provisionado con **Terraform** (modular, por entornos) y operado con un **Makefile** que automatiza el ciclo de vida completo.

> **Contexto:** primer hito del roadmap para convertirme en Platform Engineer. El clúster se instala manualmente con `kubeadm` **a propósito**: la infraestructura se automatiza, pero el `init`/`join` se hacen a mano porque es justo lo que evalúa el examen.

---

## Tabla de contenidos

- [Objetivo y alcance](#objetivo-y-alcance)
- [Arquitectura](#arquitectura)
- [Estructura del repositorio](#estructura-del-repositorio)
- [Requisitos previos](#requisitos-previos)
- [Configuración manual en AWS (one-time)](#configuración-manual-en-aws-one-time)
- [Decisiones de diseño de Terraform](#decisiones-de-diseño-de-terraform)
- [Uso](#uso)
- [Instalación del clúster con kubeadm](#instalación-del-clúster-con-kubeadm)
- [Gestión de costes](#gestión-de-costes)
- [Roadmap / próximos pasos](#roadmap--próximos-pasos)
- [Notas y aprendizajes](#notas-y-aprendizajes)

---

## Objetivo y alcance

| | |
| --- | --- |
| **Objetivo** | Practicar operación de clústeres Kubernetes de cara al CKA |
| **Región principal** | `eu-north-1` (Estocolmo) |
| **Región de facturación** | `us-east-1` (obligatorio para métricas de Billing) |
| **SO de los nodos** | Ubuntu 22.04 LTS |
| **Kubernetes** | v1.35 (versión objetivo del CKA en 2026) |
| **Runtime** | containerd (cgroup driver `systemd`) |
| **Topología por defecto** | 1 control-plane + 2 workers |
| **Naturaleza** | Efímero y con coste controlado (se apaga/destruye cuando no se usa) |

---

## Arquitectura

```mermaid
flowchart TB
    subgraph AWS["AWS · eu-north-1"]
        subgraph VPC["VPC 10.0.0.0/16"]
            IGW["Internet Gateway"]
            subgraph SUBNET["Subred pública 10.0.1.0/24 · 1 AZ"]
                M["control-plane<br/>t3.medium"]
                W1["worker-1<br/>t3.small"]
                W2["worker-2<br/>t3.small"]
            end
        end
        SG["Security Group del clúster<br/>allow-all intra-SG + SSH/6443 opcional"]
        IAM["IAM Role + Instance Profile<br/>SSM + CloudWatch"]
        S3["S3 · remote state<br/>+ lockfile nativo"]
        CW["CloudWatch<br/>logs + alarmas"]
    end
    Admin["Admin (tú)"] -->|SSM Session Manager| M
    Admin -->|SSM Session Manager| W1
    Admin -->|SSM Session Manager| W2
    IGW --- SUBNET
    M -.->|kubeadm join| W1
    M -.->|kubeadm join| W2
    SG -.-> M
    IAM -.-> M
```

**Decisiones de red clave:**

- Una sola **subred pública** en una única AZ. Es un lab: los nodos deben verse sin restricciones, y en single-AZ se evita el coste de un NAT Gateway (~30 €/mes) y el tráfico cross-AZ.
- **Sin NAT Gateway.** La salida a internet (descargar containerd, binarios de k8s, manifiestos del CNI) va por el Internet Gateway con IP pública.
- **Un único Security Group** con regla *self-reference* que permite **todo el tráfico entre nodos** del mismo grupo. Kubernetes necesita comunicación sin restricciones entre control-plane y workers (API server, etcd, kubelet, CNI, NodePorts…); abrirlo puerto a puerto en un lab solo añade fricción.

---

## Estructura del repositorio

```text
dgarcred-aws-cka-lab/
└── terraform/
    ├── Makefile                     # ciclo de vida del lab (init/plan/apply/destroy/stop/start)
    ├── environments/
    │   └── dev/                     # entorno autónomo (su propio provider/backend/outputs)
    │       ├── backend.tf           # config del backend S3 (bucket se inyecta en 'init')
    │       ├── backend.hcl          # parámetros extra del backend
    │       ├── providers.tf         # versiones pinned + default_tags
    │       ├── data.tf              # data sources (AMI Ubuntu, AZs, caller identity)
    │       ├── locals.tf            # tags comunes + naming derivado
    │       ├── variables.tf         # entradas (defaults viven aquí)
    │       ├── dev.tfvars           # valores del entorno dev
    │       ├── main.tf              # cableado de los módulos
    │       └── outputs.tf           # outputs (incl. instance_ids para el Makefile)
    └── modules/
        ├── vpc/                     # VPC, IGW, subred pública, routing
        ├── security-groups/         # SG del clúster (reglas dedicadas v5)
        ├── iam/                     # rol EC2 + instance profile (SSM/CloudWatch)
        ├── ec2/                     # instancias + bootstrap kubeadm (user_data)
        └── cloudwatch/              # log group + alarmas de status check
```

**Principio rector:** cada carpeta de `environments/` es un *workspace completamente autónomo*. Añadir `environments/staging/` es copiar `dev/` y cambiar el `.tfvars`, sin tocar nada compartido.

---

## Requisitos previos

| Herramienta | Versión | Notas |
| --- | --- | --- |
| Terraform | ≥ 1.10 | El *lockfile* nativo de S3 (`use_lockfile`) requiere 1.10+ |
| AWS CLI | v2 | Necesaria para el flujo de IAM Identity Center (SSO) |
| make | cualquiera | Orquesta los comandos de Terraform |
| jq | cualquiera | Usado por los targets `stop`/`start` para parsear `instance_ids` |
| Cuenta AWS | — | Con IAM Identity Center activado y un perfil CLI llamado `cka-lab` |

Autenticación (sesión SSO):

```bash
aws sso login --profile cka-lab
aws sts get-caller-identity --profile cka-lab   # verifica que devuelve tu Account ID
```

---

## Configuración manual en AWS (one-time)

Todo lo siguiente se hizo **a mano en la consola**, porque son cimientos de la cuenta que no tiene sentido gestionar desde el Terraform del lab (o que deben existir antes de poder ejecutarlo).

### Seguridad de la cuenta

- **MFA** activada en el usuario **root** (correo Gmail).
- **IAM Identity Center** activado en `eu-north-1`: actúa como IdP gestionado por AWS y permite el acceso por SSO desde la CLI, además de gestionar múltiples cuentas bajo una *management account* (`dgarcred`) mediante **OUs** y **SCPs**.
- **IAM** (uso inicial, antes del SSO): grupo `admins`, usuario `daniel.garciar` añadido al grupo. El acceso recomendado ahora es vía SSO.
- **GitHub:** claves SSH configuradas a nivel de usuario.

### Backend de estado (Terraform remote state)

- **Bucket S3** creado manualmente, con **versionado** y **cifrado** activados. El nombre incluye el Account ID y la región para ser único; nunca se hardcodea (ver [decisiones](#backend-remoto-en-s3)).
- **Sin tabla DynamoDB.** Inicialmente se creó `terraform-state-lock`, pero se **eliminó** al adoptar el parámetro `use_lockfile` (bloqueo nativo de S3, disponible desde Terraform 1.10).

### Guardarraíles de coste (observabilidad de facturación)

> **Importante:** las métricas de **Billing solo existen en `us-east-1`**. AWS centraliza ahí toda la facturación aunque los recursos estén en otra región. CloudWatch y SNS son **regionales**: define las alarmas de recursos en la región donde están, y las de billing en `us-east-1`.

- **Billing preferences** → *CloudWatch billing alerts* habilitadas.
- **SNS**: topic `alarms-topic` en `eu-north-1` (para alarmas de recursos) y un topic separado en `us-east-1` para facturación; ambos suscritos a `dgarcred@gmail.com`.
- **CloudWatch (us-east-1)**: alarma que notifica cuando el coste de la cuenta ≥ 10 € → SNS → email.
- **AWS Budgets**: presupuesto *"My Monthly Cost Budget"* de 30 € con alertas al 50 %, 85 % y 100 % del coste real, y al 100 % del coste previsto → email.

---

## Decisiones de diseño de Terraform

### Entornos autónomos

Cada entorno (`environments/dev/`) tiene su propio `providers.tf`, `backend.tf` y `outputs.tf`. No depende de ficheros compartidos en la raíz, lo que evita ambigüedad sobre "dónde se ejecuta el apply" y hace que replicar entornos sea trivial.

### Backend remoto en S3

El estado vive en S3 con la key `cka-lab/dev/terraform.tfstate`, cifrado y con bloqueo nativo (`use_lockfile`). **El nombre del bucket no está hardcodeado:** el `Makefile` lo resuelve en tiempo de `init` a partir del Account ID (`aws sts get-caller-identity`) y lo inyecta con `-backend-config`. Así el mismo código funciona en cualquier cuenta sin editar ficheros.

### Versionado *pinned* del provider

`providers.tf` fija `required_version` de Terraform y `aws ~> 5.50`. **Es un requisito real**, no cosmético: el módulo de security groups usa los recursos `aws_vpc_security_group_ingress_rule` / `egress_rule`, que solo existen a partir del **AWS provider v5**.

### `locals.tf` para tags y naming

Los valores *derivados* (tags comunes, nombres tipo `cka-lab-dev-master`) viven en `locals.tf`, nunca en `variables.tf`. Las variables son *entradas*; los locals son *cálculos*.

### `data.tf` para consultas de solo lectura

Los data sources (AMI de Ubuntu, AZs disponibles, caller identity) van aislados. La **AMI se resuelve dinámicamente** (`most_recent` de Canonical), así nunca se hardcodea un `ami-xxxx` que caduca o es específico de una región.

### Estrategia de tagging

Los tags comunes se definen una vez en `locals.common_tags` y se propagan a **todos** los recursos vía `default_tags` en el provider. Cada recurso añade además su tag `Name` propio. Un único punto de verdad para el etiquetado.

### Variables de módulo sin defaults

Los defaults viven **solo en la raíz** (`variables.tf`). Los módulos declaran sus variables **sin default**, de modo que `main.tf` siempre pasa los valores explícitamente. Esto hace el contrato de cada módulo evidente y evita defaults "fantasma" ocultos en dos sitios.

### `for_each` en lugar de `count`

Las instancias se crean con `for_each` sobre un mapa `nombre => {rol, tipo}`. Las claves son estables (`cka-lab-dev-worker-1`, `-2`…): subir `worker_count` no recrea las que ya existen, y quitar un nodo intermedio no desplaza índices como haría `count`.

### Seguridad de las instancias

- **Acceso por SSM Session Manager**: el rol IAM lleva `AmazonSSMManagedInstanceCore`, así se entra a los nodos **sin clave SSH ni abrir el puerto 22**. El acceso SSH clásico queda como opción (`key_name` + `allowed_ssh_cidr`).
- **IMDSv2 obligatorio** (`http_tokens = "required"`).
- **Disco raíz gp3 cifrado** de 30 GiB (el default de Ubuntu, 8 GiB, se queda corto para imágenes de contenedor).

### Bootstrap del nodo (`user_data`)

Renderizado con `templatefile()`, automatiza lo repetitivo e idempotente en **todos** los nodos: desactivar swap, cargar módulos de kernel (`overlay`, `br_netfilter`), aplicar `sysctl`, instalar **containerd** con `SystemdCgroup=true` e instalar `kubeadm`/`kubelet`/`kubectl` (v1.35) desde el repositorio oficial `pkgs.k8s.io` con `apt-mark hold`. **No ejecuta `kubeadm init`/`join`**: eso se hace a mano (ver runbook).

### Módulos

| Módulo | Responsabilidad | Salidas principales |
| --- | --- | --- |
| `vpc` | VPC, IGW, subred pública, route table y asociación | `vpc_id`, `public_subnet_id` |
| `security-groups` | SG del clúster (self-reference + SSH/6443 opcional) | `cluster_sg_id` |
| `iam` | Rol EC2 + instance profile (SSM, CloudWatch opcional) | `instance_profile_name` |
| `ec2` | Instancias master/worker + bootstrap kubeadm | `instance_ids`, `master_nodes`, `worker_nodes` |
| `cloudwatch` | Log group + alarma de status check por instancia | `log_group_name` |

> El output `instance_ids` es una **lista** a propósito: es lo que consumen los targets `make stop` / `make start` mediante `terraform output -json instance_ids | jq -r '.[]'`.

---

## Uso

Flujo típico de una sesión de práctica:

```bash
cd terraform

aws sso login --profile default   # 1. autenticarse
make init                         # 2. init (resuelve el bucket dinámicamente)
make plan                         # 3. revisar el plan
make apply                        # 4. crear la infraestructura
# ... practicar CKA ...
make stop                         # 5. apagar instancias al terminar el día (sin destruir)
make start                        # 6. reencenderlas al día siguiente
make destroy                      # 7. destruir todo cuando ya no se necesite
```

### Targets del Makefile

| Target | Qué hace |
| --- | --- |
| `init` | `terraform init` con el bucket de estado inyectado dinámicamente |
| `plan` | `terraform plan` con `-var-file=<env>.tfvars` |
| `apply` | `terraform apply` (auto-approve) |
| `destroy` | `terraform destroy` |
| `fmt` | `terraform fmt -recursive` |
| `stop` | Apaga las instancias EC2 (leídas del output `instance_ids`) sin tocar el estado |
| `start` | Reenciende esas instancias |

Cambiar de entorno: `make apply ENV=staging` (cuando exista `environments/staging/`).

---

## Instalación del clúster con kubeadm

Tras `make apply`, conéctate al **control-plane** (por SSM o SSH) y ejecuta:

```bash
# En el control-plane
sudo kubeadm init --pod-network-cidr=192.168.0.0/16

# kubeconfig para tu usuario
mkdir -p $HOME/.kube && sudo cp /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# CNI (Calico) — comprueba la versión estable actual en la doc de Calico
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.28.0/manifests/calico.yaml

# Comando de unión para los workers
kubeadm token create --print-join-command
```

En **cada worker**, pega el `sudo kubeadm join ...` que imprimió el paso anterior. Verifica con:

```bash
kubectl get nodes -o wide   # esperar a que todos estén Ready
```

> El pod CIDR `192.168.0.0/16` (default de Calico) no colisiona con la VPC `10.0.0.0/16`.
> Si abres el API server (6443) a tu IP para usar `kubectl` en local, añade `--apiserver-cert-extra-sans=<IP_PUBLICA_MASTER>` al `kubeadm init`.

### Puertos de Kubernetes (referencia)

En este lab todos quedan cubiertos por la regla *allow-all* intra-SG, pero conviene conocerlos para el examen:

| Componente | Puerto(s) |
| --- | --- |
| API server | 6443 |
| etcd | 2379–2380 |
| kubelet | 10250 |
| kube-scheduler | 10259 |
| kube-controller-manager | 10257 |
| NodePort Services | 30000–32767 |

---

## Gestión de costes

Al ser un lab de estudio, el coste se controla activamente:

- **`make stop` / `make start`**: apaga las instancias al terminar cada sesión (no se paga cómputo, solo el disco EBS) y las reenciende al día siguiente sin recrear nada.
- **`make destroy`**: elimina toda la infraestructura cuando no se vaya a usar en un tiempo.
- **Budget de 30 €** + **alarma de coste a 10 €** avisan por email si algo se dispara.
- Single-AZ y sin NAT Gateway para no arrastrar costes fijos.

---

## Roadmap / próximos pasos

- [ ] Ejecutar el primer `apply` completo y levantar el clúster con kubeadm
- [ ] Practicar los dominios del CKA (troubleshooting, workloads, networking, storage, cluster maintenance)
- [ ] Añadir `check-auth` a todos los targets del Makefile (fail-fast si la sesión SSO caducó)
- [ ] Módulo `cloudwatch`: instalar el CloudWatch agent para métricas de CPU/memoria/disco
- [ ] Automatización total opcional: el master publica el *join command* en SSM Parameter Store y los workers se unen solos
- [ ] Añadir `environments/staging/` como copia de `dev/`
- [ ] Pipeline de CI (fmt/validate/plan en cada PR)
- [ ] Evaluar HA del control-plane (multi-master) como ejercicio avanzado

---

## Notas y aprendizajes

- **Billing es global pero sus métricas viven en `us-east-1`.** CloudWatch, SNS, logs y alarmas son regionales; planifica un topic SNS por región si trabajas en varias.
- **Los data sources consultan, los resources crean.** Usar `data "aws_ami"` evita hardcodear AMIs que caducan.
- **`use_lockfile`** sustituye a la tabla DynamoDB para el *locking* del estado (Terraform ≥ 1.10).
- **IAM Identity Center** es un IdP gestionado por AWS: OUs agrupan cuentas, y las SCPs aplican límites de permisos a todas las cuentas bajo la *management account*.
- El clúster se instala a mano con `kubeadm` **de forma deliberada**: la infra se automatiza, pero operar el clúster es la habilidad que certifica el CKA.

---

## Resumen de comandos para arrancar el laboratorio

```bash
# EN WSL
make sso-login
make init
make plan
make apply
make ec2-describe-instances
make ssm-describe-instance-information

# EN EL CONTROL PLANE:
make ssm-connect-master-1
# Comprobaciones
sudo systemctl status containerd --no-pager # activo
sudo systemctl status kubelet --no-pager # con errores porque no existe el /etc/kubernetes/kubelet.conf
sudo journalctl -u kubelet -n 30 --no-pager # comprobar los errores
swapon --show # no debería devolver nada
lsmod | grep -E 'overlay|br_netfilter' # se debería ver overlay y br_netfilter
sysctl net.ipv4.ip_forward # debe devolver 1
sysctl net.bridge.bridge-nf-call-iptables # debe devolver 1
sudo systemctl is-active containerd # debe devolver active
kubeadm version
kubelet --version
kubectl version --client
hostname && hostname -I && ip route get 8.8.8.8

# Inicializar kubernetes
sudo kubeadm init --pod-network-cidr=192.168.0.0/16
# > Si abres el API server (6443) a tu IP para usar `kubectl` en local, añade `--apiserver-cert-extra-sans=<IP_PUBLICA_MASTER>` al `kubeadm init`.

# kubeconfig para el usuario
mkdir -p $HOME/.kube && sudo cp /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config
kubectl get nodes # estado NotReady porque todavía no hay CNI
kubectl get pods -A

# CNI (Calico) — comprobar la versión estable en la doc de calico
# > El pod CIDR `192.168.0.0/16` (default de Calico) no colisiona con la VPC `10.0.0.0/16`.
kubectl apply -f https://raw.githubusercontent.com/projectcalico/calico/v3.32.1/manifests/calico.yaml
kubectl get pods -A
kubectl get nodes -o wide # nodo maestro debería pasar a Ready
kubectl get pods -n kube-system -o wide # comprobar que los pods de calico están running

# Comando de unión para los workers
kubeadm token create --print-join-command
exit

# EN CADA WORKER:
make ssm-connect-worker-x
# Comprobaciones
sudo systemctl is-active containerd
sudo systemctl is-active kubelet
swapon --show
kubeadm version
ip route
ping -c 3 <MASTER_PRIVATE_IP>

# Ejecutar el comando sudo kubeadm join que me dio el master
sudo kubeadm join ...
sudo systemctl status kubelet --no-pager
sudo journalctl -u kubelet -n 50 --no-pager
exit

# EN EL CONTROL PLANE
make ssm-connect-master-1
kubectl get nodes -o wide
kubectl cluster-info

# Etiquetar workers
kubectl label node cka-lab-dev-worker-1 node-role.kubernetes.io/worker=""
kubectl label node cka-lab-dev-worker-2 node-role.kubernetes.io/worker=""

# Probar NGINX
kubectl create deployment nginx --image=nginx
kubectl get deployments
kubectl get pods -o wide
kubectl expose deployment nginx --port=80 --type=ClusterIP
kubectl get svc
kubectl describe deployment nginx
kubectl delete deployment nginx
kubectl delete service nginx

# Próximos pasos:
# WSL
#  │
#  │ kubectl
#  │
#  ▼
# localhost:6443
#  │
#  │ SSM port forwarding
#  ▼
# EC2 control-plane:6443
#  │
#  ▼
# kube-apiserver
#
# sin abrir 6443 a Internet y sin copiar admin.conf de forma insegura
```

*Proyecto personal de laboratorio. La infraestructura es efímera y está pensada para estudio, no para producción.*
