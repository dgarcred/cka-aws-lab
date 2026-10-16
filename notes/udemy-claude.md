# Certified Kubernetes Administrator (CKA) with Practice Tests

Apuntes del curso Udemy de Mumshad Mannambeth para el CKA, ampliados como material de estudio de referencia (2026).

> **Estado del examen (2026).** Performance-based, 100% en terminal, remoto y proctorizado. ~15-20 tareas en **2h**, corte **66%**. Cinco dominios con peso: **Troubleshooting 30%**, **Cluster Architecture, Installation & Configuration 25%**, **Services & Networking 20%**, **Workloads & Scheduling 15%**, **Storage 10%**. Se ejecuta sobre una versión reciente de Kubernetes (en 2026, ~v1.34/1.35: valida siempre el `CHANGELOG` del curriculum en el repo `cncf/curriculum`). Incluye **2 sesiones de killer.sh**. Documentación permitida durante el examen: `kubernetes.io/docs`, `kubernetes.io/blog`, `helm.sh/docs`. Sin Google, GitHub ni Stack Overflow.
>
> **Regla de oro de priorización:** Troubleshooting pesa el doble que Storage. Si vas justo de tiempo o de energía de estudio, el orden de rentabilidad es Troubleshooting → Cluster Architecture → Networking → Workloads → Storage. Cada tarea muestra su peso (%); empieza por las de mayor peso que domines y deja para el final las dudosas. El crédito es parcial por tarea.

---

## Sección 1 - Notas

### Setup del entorno de examen (memorízalo, te ahorra minutos)

En la terminal del examen ya vienen preconfigurados `alias k=kubectl` y el autocompletado. Lo primero que haces al empezar:

```bash
# Verifica el contexto de CADA tarea. Cada pregunta indica un contexto distinto.
kubectl config use-context <contexto-de-la-tarea>

# Tus dos atajos imprescindibles
export do="--dry-run=client -o yaml"   # generar YAML sin aplicar
export now="--force --grace-period=0"  # borrado inmediato de pods

# Autocompletado y alias (por si el contexto cambia de shell)
source <(kubectl completion bash)
alias k=kubectl
complete -o default -F __start_kubectl k
```

Con esto, generar un pod base es `k run nginx --image=nginx $do > pod.yaml`.

### Principios de gestión del tiempo

- **Nunca escribas YAML desde cero.** Genera la base con imperativos + `$do`, y edita solo lo necesario.
- **`kubectl explain recurso.campo --recursive`** es tu salvavidas cuando no recuerdas la estructura de un manifiesto y no quieres perder tiempo en los docs.
- **Marca (flag) y salta.** Si una tarea se atasca >8 min, apúntala en una nota y sigue. Vuelves al final.
- **Copia YAML de ejemplo desde `kubernetes.io/docs`** para NetworkPolicy, PV/PVC, RBAC y Gateway API: son los recursos con estructura más tediosa de memorizar.
- **`tmux`** está disponible: útil para dividir panel (editor + logs) en tareas de troubleshooting.

### Anti-patrón personal a vigilar

En tu caso, el riesgo no es saber Kubernetes: es sobre-optimizar la respuesta. En el examen **la elegancia no puntúa, el resultado sí**. Un Deployment editado a mano que funciona vale igual que uno "perfecto". Resuelve, valida (`kubectl get`, `kubectl describe`, `curl`), y pasa a la siguiente.

---

## Sección 2 - Core Concepts

### Cluster Architecture

**Explicación.** Un clúster se divide en **control plane** (el cerebro) y **worker nodes** (donde corren las cargas). El control plane expone la API declarativa y ejecuta los bucles de reconciliación que llevan el estado actual hacia el estado deseado guardado en etcd.

Componentes del control plane:

- **kube-apiserver**: única puerta de entrada. Todo (kubectl, controllers, kubelet) habla con la API. Autentica, autoriza (RBAC), pasa por admission controllers y persiste en etcd.
- **etcd**: base de datos clave-valor distribuida (Raft). Única fuente de verdad del estado del clúster.
- **kube-scheduler**: decide en qué nodo va cada Pod nuevo (sin asignar). No lo arranca, solo escribe `nodeName`.
- **kube-controller-manager**: agrupa los controllers (Node, ReplicaSet, Deployment, Endpoints, ServiceAccount…). Bucles de reconciliación.
- **cloud-controller-manager** (opcional): integra con el proveedor cloud (LoadBalancers, rutas, nodos).

Componentes del worker:

- **kubelet**: agente del nodo. Recibe PodSpecs, habla con el runtime vía CRI, gestiona el ciclo de vida y las probes, reporta estado.
- **kube-proxy**: implementa Services a nivel de red (iptables/IPVS). Programa reglas para el VIP del Service.
- **container runtime**: containerd (o CRI-O). Ejecuta los contenedores.

**Tip CKA.** En kubeadm, los componentes del control plane corren como **static pods** definidos en `/etc/kubernetes/manifests/`. Si el apiserver no arranca, ahí es donde miras primero. El kubelet y kube-proxy son procesos/DaemonSet, no static pods del control plane (salvo kubelet, que es un servicio systemd en el host).

**Preguntas típicas.** "¿Dónde están los manifiestos de los componentes estáticos?" (`/etc/kubernetes/manifests`). "¿Qué componente decide el nodo destino de un Pod?" (scheduler). "¿Quién persiste el estado?" (etcd).

### Docker vs ContainerD

**Explicación.** Desde Kubernetes **1.24 se eliminó dockershim**: el kubelet ya no habla con Docker Engine. El runtime por defecto es **containerd** (implementa la interfaz **CRI**). Docker como herramienta de build sigue existiendo, pero no es el runtime del clúster.

Herramientas que debes distinguir:

- **`crictl`**: CLI de depuración que habla CRI directamente (containerd/CRI-O). Es la herramienta "oficial" para el examen cuando kubectl no basta (p.ej. contenedor que no llega a Pod).
- **`nerdctl`**: CLI con UX tipo Docker sobre containerd.
- **`ctr`**: CLI de bajo nivel de containerd (namespaces distintos, poco amigable).

```bash
# crictl usa la config en /etc/crictl.yaml (runtime-endpoint al socket de containerd)
crictl ps                 # contenedores en ejecución
crictl pods               # sandboxes (pods)
crictl images
crictl logs <container-id>
crictl inspect <id>
```

**Tip CKA.** Si un Pod está `ContainerCreating` o el kubelet no lo levanta y `kubectl logs` no da nada, entra al nodo (`ssh`) y usa `crictl ps -a` + `crictl logs`. También `journalctl -u kubelet` y `systemctl status containerd`.

**Preguntas típicas.** Rara vez piden usar crictl directamente, pero en troubleshooting de nodo aparece. Sabe que `docker` NO estará disponible como runtime.

### ETCD

**Explicación.** Almacén clave-valor distribuido que guarda TODO el estado del clúster bajo el prefijo `/registry`. Usa consenso **Raft**; necesita quórum (mayoría) → número **impar** de miembros (3, 5, 7). Puertos: **2379** (cliente) y **2380** (peer).

Ubicaciones clave en kubeadm:

- Manifiesto: `/etc/kubernetes/manifests/etcd.yaml`
- Datos: `/var/lib/etcd`
- Certificados: `/etc/kubernetes/pki/etcd/` (`ca.crt`, `server.crt`, `server.key`)

Comandos base (siempre `ETCDCTL_API=3`):

```bash
ETCDCTL_API=3 etcdctl member list \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key
```

**Tip CKA.** Los flags de certificados son la parte que más gente falla. Para no memorizarlos, **léelos del manifiesto** `etcd.yaml` (`--cert-file`, `--key-file`, `--trusted-ca-file`, `--listen-client-urls`). El backup/restore se cubre en la Sección 6.

**Preguntas típicas.** "¿Cuántos miembros para tolerar el fallo de 1 nodo?" (mínimo 3). "¿Puerto de cliente de etcd?" (2379).

### Kube API Server

**Explicación.** El componente central. Flujo de una petición: **Authentication → Authorization (RBAC) → Admission Controllers (mutating y validating) → validación de esquema → persistencia en etcd**. Es el único que habla con etcd directamente.

Config en kubeadm: `/etc/kubernetes/manifests/kube-apiserver.yaml`. Flags que importan para el examen: `--etcd-servers`, `--enable-admission-plugins`, `--authorization-mode=Node,RBAC`, `--client-ca-file`, `--service-cluster-ip-range`.

**Tip CKA.** Si tocas `kube-apiserver.yaml` y el YAML queda mal, el kubelet no podrá arrancar el static pod y **perderás acceso a la API**. Haz siempre `cp kube-apiserver.yaml /tmp/` antes de editar. El static pod se recrea solo al guardar el fichero (el kubelet vigila el directorio).

**Preguntas típicas.** Añadir un admission plugin, cambiar el rango de service IPs, diagnosticar por qué la API no responde tras un cambio.

### Kube Controller Manager

**Explicación.** Ejecuta los bucles de control: Node controller (marca nodos NotReady, evicción tras `--pod-eviction-timeout`), ReplicaSet, Deployment, Job, Endpoint(Slice), ServiceAccount + token controllers. Cada uno reconcilia estado deseado vs real.

Config: `/etc/kubernetes/manifests/kube-controller-manager.yaml`. Flags relevantes: `--node-monitor-grace-period`, `--cluster-signing-cert-file` (firma CSRs, ver Certificates API).

**Tip CKA.** Si los ServiceAccounts no reciben token, o los CSRs no se firman, mira este componente (`kubectl -n kube-system logs kube-controller-manager-<node>`).

### Kube Scheduler

**Explicación.** Asigna Pods `Pending` sin `nodeName`. Dos fases: **Filtering** (nodos viables: recursos, taints, nodeSelector, affinity) y **Scoring** (prioriza el mejor). Escribe `spec.nodeName` mediante binding.

**Tip CKA.** Si un Pod queda `Pending`, `kubectl describe pod` en Events te dice el motivo del scheduler: `Insufficient cpu/memory`, `node(s) had untolerated taint`, `didn't match node selector/affinity`. Los static pods **no** pasan por el scheduler (los levanta el kubelet directamente).

### Kubelet

**Explicación.** Agente por nodo. No se instala vía kubeadm como pod: es un **servicio systemd**. Registra el nodo, recibe PodSpecs (de la API o de `/etc/kubernetes/manifests` para static pods), habla con containerd vía CRI, ejecuta probes, monta volúmenes y reporta estado.

Depuración de nodo:

```bash
systemctl status kubelet
journalctl -u kubelet -f
# Config del kubelet:
cat /var/lib/kubelet/config.yaml
cat /etc/kubernetes/kubelet.conf   # kubeconfig del kubelet
```

**Tip CKA.** Es el epicentro del troubleshooting de nodos `NotReady`. Causas frecuentes: kubelet parado, certificado del kubelet caducado/mal, `--container-runtime-endpoint` incorrecto, swap activado (Kubernetes exige swap off salvo config explícita), o CNI no instalado.

**Preguntas típicas.** "Nodo NotReady, arréglalo." Casi siempre: `systemctl start/enable kubelet`, arreglar config, o el socket del runtime.

### Kube Proxy

**Explicación.** DaemonSet en `kube-system`. Implementa el modelo de Services programando reglas en el nodo (por defecto **iptables**; alternativa **IPVS** para escala). Traduce el ClusterIP virtual a los endpoints (Pods) reales, con balanceo.

**Tip CKA.** Si un Service no enruta pero los Pods están sanos, sospecha de kube-proxy (`kubectl -n kube-system get ds kube-proxy`, logs) o de EndpointSlices vacíos (selector del Service mal). En clústeres con Cilium en modo kube-proxy replacement puede no existir.

### Pods

**Explicación.** Unidad mínima de despliegue. Uno o más contenedores que comparten red (misma IP y puertos) y pueden compartir volúmenes. Efímeros por diseño.

Imperativos esenciales (velocidad de examen):

```bash
k run nginx --image=nginx                      # pod directo
k run nginx --image=nginx $do > pod.yaml       # generar YAML
k run tmp --image=busybox --rm -it --restart=Never -- sh   # pod efímero de debug
k run nginx --image=nginx --port=80 --labels="app=web,tier=front"
k run nginx --image=nginx --env="KEY=val" --command -- sleep 3600
```

**Tip CKA.** `--dry-run=client -o yaml` para generar y luego editar. Para un contenedor de pruebas de red, `busybox` con `wget -O-` o `nslookup`. Recuerda que **`kubectl run` solo crea Pods** (los Deployments se crean con `kubectl create deployment`).

**Preguntas típicas.** Crear un Pod con imagen, comando, env, labels y puerto concretos. Multi-container (ver Sección 5).

### ReplicaSets

**Explicación.** Garantiza N réplicas de un Pod mediante un `selector` (matchLabels) que debe coincidir con las labels del template. Rara vez se crea a mano (lo gestiona el Deployment), pero el examen puede pedir arreglar un selector roto.

**Tip CKA.** Si un ReplicaSet no crea Pods o crea de más, casi siempre es **desajuste entre `selector.matchLabels` y `template.metadata.labels`**. `kubectl scale rs <name> --replicas=N` para escalar; `kubectl get rs` y `kubectl describe rs`.

**Preguntas típicas.** Corregir el número de réplicas o un selector/label mal puesto en un manifiesto dado.

### Deployments

**Explicación.** Abstracción sobre ReplicaSets que añade **rollouts declarativos, historial y rollbacks**. Es el workload por defecto para apps stateless.

```bash
k create deployment web --image=nginx --replicas=3
k scale deployment web --replicas=5
k set image deployment/web nginx=nginx:1.27
k rollout status deployment/web
k rollout history deployment/web
k rollout undo deployment/web
k edit deployment web
```

**Tip CKA.** `kubectl create deployment ... $do > deploy.yaml` para plantilla. La estrategia por defecto es **RollingUpdate** (`maxSurge`/`maxUnavailable`). Ver Sección 5 para rollouts/rollbacks en detalle.

### Services

**Explicación.** IP virtual estable + DNS para un conjunto de Pods (seleccionados por labels), con balanceo. Tipos:

- **ClusterIP** (default): accesible solo dentro del clúster.
- **NodePort**: abre un puerto (**30000-32767**) en todos los nodos.
- **LoadBalancer**: pide un LB al cloud (encima de NodePort).
- **ExternalName**: alias DNS (CNAME), sin selector.
- **Headless** (`clusterIP: None`): sin VIP, DNS devuelve las IPs de los Pods (StatefulSets).

```bash
k expose deployment web --port=80 --target-port=8080            # ClusterIP
k expose deployment web --type=NodePort --port=80
k create service clusterip mysvc --tcp=80:8080
```

**Tip CKA.** El Service enruta a los Pods cuyos labels casan con su `selector`; comprueba `kubectl get endpoints <svc>` / `kubectl get endpointslices`. Endpoints vacíos = selector mal o Pods no Ready.

**Preguntas típicas.** Exponer un Deployment por NodePort en un puerto concreto; arreglar un Service sin endpoints.

### Namespaces

**Explicación.** Particiones lógicas para aislar y organizar recursos, aplicar ResourceQuotas/LimitRanges y RBAC. Namespaces del sistema: `kube-system`, `kube-public`, `kube-node-lease`, `default`.

DNS entre namespaces: `<service>.<namespace>.svc.cluster.local`.

```bash
k create namespace dev
k get pods -n dev
k get pods -A                      # todos los namespaces
k config set-context --current --namespace=dev   # cambiar ns por defecto
```

**Tip CKA.** **Lee siempre el namespace de la tarea.** Un error clásico es crear el recurso en `default`. Usa `-n` en cada comando o fija el namespace del contexto. `kubens` (Sección 7) acelera el cambio si está disponible.

---

## Sección 3 - Scheduling

### Manual Scheduling

**Explicación.** Puedes saltarte el scheduler fijando `spec.nodeName` en el Pod. El kubelet del nodo lo arranca directamente. Útil cuando el scheduler está caído o para forzar ubicación.

```yaml
spec:
  nodeName: node01   # binding manual, sin pasar por el scheduler
```

Alternativa a posteriori (Pod ya Pending): crear un objeto `Binding` vía API, pero en el examen edita/recrea el Pod con `nodeName`.

**Tip CKA.** No puedes hacer `kubectl edit pod` sobre `nodeName` de un Pod existente (campo inmutable): borra y recrea con el manifiesto. Si el scheduler está parado, esta es la forma de colocar Pods.

**Preguntas típicas.** "El scheduler no funciona, coloca este Pod en node01."

### Labels and Selectors

**Explicación.** Labels = pares clave/valor para organizar y seleccionar. Selectors filtran. Base de Services, ReplicaSets, affinity, NetworkPolicy, `kubectl get -l`.

```bash
k get pods -l env=prod
k get pods -l 'env in (prod,staging)'
k get pods --show-labels
k label pod nginx tier=frontend
k label pod nginx tier-           # eliminar label
```

`matchLabels` (igualdad) vs `matchExpressions` (In/NotIn/Exists).

**Tip CKA.** Annotations ≠ labels: las annotations no se seleccionan, solo guardan metadatos. Muchas tareas se resuelven con un simple `-l`.

### Taints and Tolerations

**Explicación.** **Taints** en nodos repelen Pods; **tolerations** en Pods permiten tolerar un taint. Mecanismo de *repulsión* (no de atracción). Efectos:

- `NoSchedule`: no programa Pods sin toleration.
- `PreferNoSchedule`: evita, pero no garantiza.
- `NoExecute`: además **desaloja** Pods existentes sin toleration.

```bash
k taint nodes node01 key=value:NoSchedule
k taint nodes node01 key=value:NoSchedule-      # quitar taint
```

```yaml
tolerations:
- key: "key"
  operator: "Equal"
  value: "value"
  effect: "NoSchedule"
```

**Tip CKA.** Los nodos control-plane traen `node-role.kubernetes.io/control-plane:NoSchedule`. Taints/tolerations **no atraen**: un Pod con toleration puede acabar en cualquier nodo; para *fijarlo* necesitas además nodeSelector/affinity. Combinación típica de examen: taint en un nodo + toleration + nodeSelector para dedicar hardware.

**Preguntas típicas.** Aplicar/quitar un taint; hacer que un Pod tolere un taint concreto.

### Node Selectors

**Explicación.** La forma más simple de atracción: `spec.nodeSelector` exige que el nodo tenga ciertas labels. Todo o nada, sin lógica avanzada.

```bash
k label node node01 disktype=ssd
```

```yaml
spec:
  nodeSelector:
    disktype: ssd
```

**Tip CKA.** No soporta OR ni operadores. Para lógica compleja (In, NotIn, Exists, preferencias), usa nodeAffinity.

### Node Affinity

**Explicación.** Versión expresiva del nodeSelector. Dos tipos:

- `requiredDuringSchedulingIgnoredDuringExecution`: **duro** (si no casa, Pending).
- `preferredDuringSchedulingIgnoredDuringExecution`: **blando** (con peso; si no casa, igual programa).

`IgnoredDuringExecution` = una vez programado, un cambio de labels del nodo no lo desaloja.

```yaml
affinity:
  nodeAffinity:
    requiredDuringSchedulingIgnoredDuringExecution:
      nodeSelectorTerms:
      - matchExpressions:
        - key: disktype
          operator: In
          values: ["ssd"]
```

**Tip CKA.** Memoriza los nombres largos (son tediosos): copia el ejemplo de los docs. Operadores: `In`, `NotIn`, `Exists`, `DoesNotExist`, `Gt`, `Lt`. Existe también **podAffinity/podAntiAffinity** (colocar/separar Pods según otros Pods, con `topologyKey`) y **topologySpreadConstraints** para repartir réplicas por zonas/nodos: útil saber que existen.

**Preguntas típicas.** Programar un Pod solo en nodos con label X usando required affinity.

### Resource Requirements

**Explicación.** `requests` = lo que el scheduler reserva (decide ubicación). `limits` = tope que el kubelet impone en runtime. CPU en milicores (`500m` = 0.5). Memoria: superar el limit → **OOMKilled**. Superar CPU limit → throttling (no kill).

```yaml
resources:
  requests: {cpu: "250m", memory: "64Mi"}
  limits:   {cpu: "500m", memory: "128Mi"}
```

Clases QoS: **Guaranteed** (requests==limits en todos los contenedores), **Burstable** (algo definido), **BestEffort** (nada). Afecta al orden de evicción bajo presión.

**LimitRange** fija defaults/min/max por namespace; **ResourceQuota** limita el total del namespace.

**Nota 2026:** el *in-place pod resize* (cambiar requests/limits sin recrear el Pod, `resizePolicy`) es GA en versiones recientes — conócelo de oído.

**Tip CKA.** Un Pod `Pending` con evento `Insufficient memory/cpu` = requests demasiado altos para los nodos. Un Pod que reinicia con `OOMKilled` = subir el memory limit. `kubectl top pod/node` (requiere metrics-server) para ver consumo real.

### DaemonSets

**Explicación.** Una réplica del Pod **por nodo** (o por subconjunto vía nodeSelector/affinity). Uso: agentes de red (kube-proxy, CNI), logging (fluent-bit), monitoring (node-exporter). Toleran automáticamente ciertos taints del sistema.

```bash
k get ds -A
k create deployment tmp --image=x $do > ds.yaml   # y cambia kind a DaemonSet, quita replicas/strategy
```

**Tip CKA.** No hay `kubectl create daemonset`: genera un Deployment y edita `kind`, elimina `replicas` y `strategy`. Programado por el default scheduler (desde 1.12). Para que corra también en control-plane necesita tolerar sus taints.

### Static Pods

**Explicación.** Pods gestionados **directamente por el kubelet** desde `--pod-manifest-path` (por defecto `/etc/kubernetes/manifests/`), sin API server ni scheduler. El kubelet crea un *mirror pod* de solo lectura en la API. Así arranca el control plane en kubeadm.

```bash
# Ver el path del kubelet:
grep -i staticPodPath /var/lib/kubelet/config.yaml
```

**Tip CKA.** Para crear/borrar un static pod, **añades/quitas el fichero** en el directorio del nodo correcto (por SSH), no con kubectl. Reconoces un mirror pod porque su nombre acaba en el nombre del nodo (`kube-apiserver-controlplane`) y no puedes borrarlo vía API. Pregunta clásica: "crea un static pod en node01".

### Priority Classes

**Explicación.** `PriorityClass` asigna prioridad numérica a Pods. Bajo presión de recursos, Pods de mayor prioridad pueden **desalojar (preempt)** a los de menor prioridad para programarse.

```yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata: {name: high-priority}
value: 1000000
preemptionPolicy: PreemptLowerPriority   # o Never
globalDefault: false
```

Referencia en el Pod: `spec.priorityClassName: high-priority`. Clases del sistema: `system-cluster-critical`, `system-node-critical`.

**Tip CKA.** Valores altos reservados para el sistema. `preemptionPolicy: Never` = alta prioridad para colas, pero sin desalojar a otros.

### Multiple Schedulers

**Explicación.** Puedes correr un scheduler adicional y dirigir Pods a él con `spec.schedulerName`. Útil para lógica de scheduling personalizada.

```yaml
spec:
  schedulerName: my-scheduler
```

**Tip CKA.** Si un Pod referencia un scheduler inexistente, queda `Pending` para siempre (nadie lo programa) — pista de troubleshooting. El scheduler extra suele desplegarse como Deployment en kube-system con su propio `--leader-elect` y nombre.

### Scheduler Profiles

**Explicación.** Desde 1.18, un solo kube-scheduler puede exponer **varios profiles** (cada uno con su `schedulerName`) configurando plugins en las fases del *scheduling framework* (QueueSort, Filter, Score, Bind, PreBind…). Alternativa moderna a levantar binarios separados.

```yaml
# KubeSchedulerConfiguration
profiles:
- schedulerName: default-scheduler
- schedulerName: no-scoring-scheduler
  plugins:
    score:
      disabled: [{name: "*"}]
```

**Tip CKA.** Concepto más teórico; conoce que un binario puede tener múltiples profiles y que los plugins se activan/desactivan por fase.

### Admission Controllers

**Explicación.** Interceptan la petición **después de authn/authz y antes de persistir**. Dos tipos: **Mutating** (modifican el objeto, p.ej. inyectan defaults) y **Validating** (aceptan/rechazan). Ejemplos: `NamespaceLifecycle`, `LimitRanger`, `ResourceQuota`, `DefaultStorageClass`, `MutatingAdmissionWebhook`, `ValidatingAdmissionWebhook`. Los webhooks permiten lógica externa; **ValidatingAdmissionPolicy** (CEL, GA reciente) permite políticas sin webhook.

```bash
# Ver los activos:
kube-apiserver -h | grep enable-admission-plugins
# En kubeadm, editar:
/etc/kubernetes/manifests/kube-apiserver.yaml   # --enable-admission-plugins=...
```

**Tip CKA.** Habilitar `NodeRestriction` o `ResourceQuota` = editar los flags del apiserver (cuidado con romper el static pod). El orden: mutating primero, luego validating. `NamespaceExists`/`NamespaceAutoProvision` son mutuamente relevantes al crear objetos en ns inexistentes.

**Preguntas típicas.** Añadir un admission plugin a la lista del apiserver.

---

## Sección 4 - Logging & Monitoring

### Monitor Cluster Components

**Explicación.** Kubernetes **no trae** monitorización completa de serie. Para métricas básicas necesitas el **metrics-server** (agrega uso de CPU/memoria vía la Metrics API), que alimenta `kubectl top` y el HPA. Para observabilidad real se usan Prometheus + Grafana (fuera del temario, pero conócelos de nombre).

```bash
# Instalar metrics-server (si no está):
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
kubectl top nodes
kubectl top pods -A
kubectl top pod <pod> --containers
```

**Tip CKA.** En labs, metrics-server suele necesitar `--kubelet-insecure-tls` en su Deployment (certificados). Si `kubectl top` da `error: Metrics API not available`, el metrics-server no está listo. Diferencia clave: metrics-server es para **autoescalado y `top`**, no es un sistema de monitorización con histórico.

**Preguntas típicas.** "¿Qué Pod/nodo consume más CPU?" → `kubectl top ... --sort-by`. Identificar el nodo/pod con más uso.

### Managing Application Logs

**Explicación.** El kubelet captura stdout/stderr de cada contenedor. `kubectl logs` los lee. Kubernetes **no agrega logs** de forma nativa entre nodos: eso lo haría un stack tipo EFK/Loki (fuera de temario).

```bash
k logs <pod>
k logs <pod> -c <container>        # multi-container: especifica contenedor
k logs <pod> -f                    # follow
k logs <pod> --previous            # logs del contenedor anterior (tras un crash)
k logs -l app=web --tail=50        # por label
k logs <pod> --since=1h
```

**Tip CKA.** En un Pod que hace CrashLoopBackOff, **`--previous`** te da los logs del contenedor que murió (donde está el error real). En multi-container, sin `-c` kubectl elige el primero o falla: especifica siempre.

**Preguntas típicas.** Extraer una línea concreta de los logs y guardarla en un fichero: `k logs <pod> | grep <patrón> > /ruta`.

---

## Sección 5 - Application Lifecycle Management

### Rolling Updates and Rollbacks

**Explicación.** El Deployment reemplaza Pods gradualmente (**RollingUpdate**, default) controlado por `maxSurge` (cuántos de más) y `maxUnavailable` (cuántos de menos). Alternativa `Recreate` (mata todo y recrea: downtime). Cada cambio de template crea una nueva revisión (ReplicaSet).

```bash
k set image deployment/web nginx=nginx:1.27 --record
k rollout status deployment/web
k rollout history deployment/web
k rollout history deployment/web --revision=2
k rollout undo deployment/web                    # revisión anterior
k rollout undo deployment/web --to-revision=1
k rollout restart deployment/web                 # reinicio sin cambiar imagen
k rollout pause/resume deployment/web
```

**Tip CKA.** El rollback usa los **ReplicaSets antiguos** que el Deployment conserva (`revisionHistoryLimit`, default 10). `rollout restart` es la forma limpia de forzar reinicio (p.ej. tras cambiar un Secret). `--record` está deprecado pero puede aparecer.

**Preguntas típicas.** Actualizar imagen y verificar el rollout; deshacer a una revisión concreta.

### Configure Applications

**Explicación.** Separar config del código con **ConfigMaps** (no sensible) y **Secrets** (sensible, base64, no cifrado por defecto salvo EncryptionConfig en etcd). Se inyectan como env vars o como ficheros (volumen).

```bash
k create configmap app-cfg --from-literal=COLOR=blue --from-file=config.properties
k create secret generic db --from-literal=PASSWORD=1234
k create secret docker-registry regcred --docker-server=... --docker-username=... --docker-password=...
k create secret tls tls-cert --cert=path.crt --key=path.key
```

Consumo:

```yaml
envFrom:
- configMapRef: {name: app-cfg}
env:
- name: PASSWORD
  valueFrom: {secretKeyRef: {name: db, key: PASSWORD}}
volumes:
- name: cfg
  configMap: {name: app-cfg}
```

**Tip CKA.** Los env vars se fijan al arrancar: cambiar un ConfigMap usado como env **no** actualiza el Pod (necesita restart). Montado como volumen sí se actualiza (con retardo). Recuerda la triple forma: `--from-literal`, `--from-file`, `--from-env-file`. Decodificar Secret: `k get secret db -o jsonpath='{.data.PASSWORD}' | base64 -d`.

**Preguntas típicas.** Crear un ConfigMap/Secret e inyectarlo en un Pod como env o volumen.

### Scale Applications

**Explicación.** Escalado manual de réplicas.

```bash
k scale deployment web --replicas=5
k scale rs <name> --replicas=3
k scale --replicas=4 -f deploy.yaml
```

**Tip CKA.** Trivial pero frecuente. No confundir con autoscaling (HPA). `kubectl scale` es imperativo e inmediato.

### Multi Container Pods

**Explicación.** Varios contenedores en un Pod que comparten red y volúmenes, colaborando estrechamente. Patrones: **sidecar** (proxy, log shipper), **adapter**, **ambassador**. Comunicación entre ellos vía `localhost` y volúmenes compartidos (p.ej. `emptyDir`).

```yaml
spec:
  containers:
  - name: app
    image: myapp
    volumeMounts: [{name: shared, mountPath: /var/log}]
  - name: sidecar
    image: fluent/fluent-bit
    volumeMounts: [{name: shared, mountPath: /logs}]
  volumes:
  - name: shared
    emptyDir: {}
```

**Nota 2026:** los **sidecar containers nativos** (un initContainer con `restartPolicy: Always`) son GA: arrancan antes que los contenedores principales y viven todo el ciclo del Pod. Concepto que puede aparecer.

**Tip CKA.** Recuerda especificar `-c` en logs/exec. Diseña primero, edita el YAML del Pod para añadir el segundo contenedor.

### Init Containers

**Explicación.** Contenedores que corren **en orden, hasta completarse**, antes de los contenedores principales. Uso: esperar dependencias, clonar repos, migraciones, preparar ficheros. Si un initContainer falla, el Pod reintenta según su `restartPolicy`.

```yaml
spec:
  initContainers:
  - name: wait-db
    image: busybox
    command: ['sh','-c','until nslookup db; do sleep 2; done']
  containers:
  - name: app
    image: myapp
```

**Tip CKA.** Se ejecutan secuencialmente y deben terminar con éxito (exit 0). Un Pod atascado en `Init:0/1` = el primer initContainer no acaba (mira sus logs con `-c wait-db`). Diferencia con sidecar: el init **termina**; el sidecar **persiste**.

### Self Healing Applications

**Explicación.** La auto-reparación viene de los controllers (ReplicaSet recrea Pods caídos) y de las **probes**:

- **livenessProbe**: si falla, el kubelet **reinicia** el contenedor.
- **readinessProbe**: si falla, el Pod se saca de los Endpoints del Service (no recibe tráfico) pero **no** se reinicia.
- **startupProbe**: para apps de arranque lento; desactiva liveness/readiness hasta que pasa.

```yaml
livenessProbe:
  httpGet: {path: /healthz, port: 8080}
  initialDelaySeconds: 5
  periodSeconds: 10
readinessProbe:
  exec: {command: ["cat","/tmp/ready"]}
```

Métodos: `httpGet`, `tcpSocket`, `exec`, `grpc`.

**Tip CKA.** Distinción clave y muy preguntada: **liveness reinicia, readiness quita del balanceo**. Un Service sin endpoints puede deberse a readiness fallando. Ajustar `initialDelaySeconds`/`failureThreshold` es respuesta típica.

**Preguntas típicas.** Añadir una liveness/readiness probe a un contenedor con los parámetros dados.

### Autoscaling

**Explicación.**

- **HPA (Horizontal Pod Autoscaler)**: ajusta el nº de réplicas según métricas (CPU/mem vía metrics-server, o custom). Recurso `autoscaling/v2`.
- **VPA (Vertical Pod Autoscaler)**: ajusta requests/limits (add-on, no core).
- **Cluster Autoscaler**: añade/quita nodos (cloud).

```bash
k autoscale deployment web --min=2 --max=10 --cpu-percent=70
k get hpa
```

```yaml
# autoscaling/v2 con métrica de memoria
metrics:
- type: Resource
  resource:
    name: memory
    target: {type: Utilization, averageUtilization: 80}
```

**Nota 2026:** con in-place resize, el escenario de escalado vertical sin recrear Pods es real; y el HPA v2 soporta múltiples métricas y `behavior` (control de subida/bajada).

**Tip CKA.** El HPA **necesita metrics-server** y que el Deployment tenga `requests` definidos (calcula % sobre el request). Sin requests, el HPA no puede escalar por CPU. `kubectl autoscale` es el imperativo rápido.

---

## Sección 6 - Cluster Maintenance

### OS Upgrades

**Explicación.** Para mantener un nodo (parches de SO, reinicio) sin downtime: **cordon** (marca no-schedulable) + **drain** (desaloja Pods de forma controlada respetando PodDisruptionBudgets), mantenimiento, **uncordon**.

```bash
k cordon node01                                  # no acepta Pods nuevos
k drain node01 --ignore-daemonsets --delete-emptydir-data   # desaloja
# ... mantenimiento del nodo ...
k uncordon node01                                # vuelve a aceptar Pods
```

**Tip CKA.** `drain` falla si hay DaemonSets (`--ignore-daemonsets`), Pods con emptyDir (`--delete-emptydir-data`) o Pods "huérfanos" sin controller (`--force`). Si el nodo lleva `--pod-eviction-timeout` (default ~5 min) caído, el controller desaloja solo, pero para mantenimiento planificado usa drain. **cordon ≠ drain**: cordon solo evita nuevos; drain además echa los existentes.

**Preguntas típicas.** "Prepara node01 para mantenimiento sin perder cargas" → cordon/drain/uncordon.

### Kubernetes Releases

**Explicación.** Versionado **semver**: `v1.MINOR.PATCH`. Nueva minor ~cada 3-4 meses. Todos los componentes core comparten el número. **Version skew** admitido (clave para upgrades):

- **kube-apiserver**: la referencia (el más nuevo).
- **kubelet**: hasta **3 minors por debajo** del apiserver (N-3 en versiones recientes), nunca por encima.
- **kube-controller-manager/scheduler**: 1 por debajo del apiserver.
- **kubectl**: ±1 respecto al apiserver.

**Regla de upgrade:** **una minor cada vez** (no saltes de 1.32 a 1.34 directamente). Control plane primero, luego workers.

**Tip CKA.** Pregunta conceptual habitual: "¿es válido apiserver 1.33 con kubelet 1.30?" (sí, N-3). "¿kubelet más nuevo que apiserver?" (no, prohibido).

### Cluster Upgrade

**Explicación.** Secuencia con kubeadm. Se actualiza **primero el control plane**, después cada worker, drenando cada nodo.

Control plane:

```bash
# 1. Actualizar el binario kubeadm
apt-get update && apt-get install -y kubeadm=1.34.x-*
kubeadm version
# 2. Planificar
kubeadm upgrade plan
# 3. Aplicar (el primer control-plane usa 'apply')
kubeadm upgrade apply v1.34.x
# 4. Drenar el propio nodo control-plane
k drain controlplane --ignore-daemonsets
# 5. Actualizar kubelet y kubectl, reiniciar kubelet
apt-get install -y kubelet=1.34.x-* kubectl=1.34.x-*
systemctl daemon-reload && systemctl restart kubelet
k uncordon controlplane
```

Workers (uno a uno, desde el control plane o por SSH):

```bash
k drain node01 --ignore-daemonsets
# en el worker:
apt-get install -y kubeadm=1.34.x-* && kubeadm upgrade node
apt-get install -y kubelet=1.34.x-* && systemctl daemon-reload && systemctl restart kubelet
# de vuelta:
k uncordon node01
```

**Tip CKA.** Diferencia clave: el **primer control-plane usa `kubeadm upgrade apply`**, el resto de nodos (control-plane adicionales y workers) usan **`kubeadm upgrade node`**. Los repos de paquetes cambiaron a `pkgs.k8s.io` con URL por minor; en el examen los repos ya están configurados o te dan las instrucciones. Esta tarea es casi segura en el examen (dominio 25%).

**Preguntas típicas.** Actualizar el clúster de vX a vX+1 siguiendo la secuencia correcta, drenando nodos.

### Backup and Restore Methods

**Explicación.** Dos enfoques:

1. **Backup declarativo de recursos**: `kubectl get all -A -o yaml > backup.yaml` (o Velero). Guarda objetos, no el estado interno de etcd.
2. **Snapshot de etcd** (el que importa en el examen): copia binaria consistente del datastore.

```bash
# BACKUP
ETCDCTL_API=3 etcdctl snapshot save /opt/snapshot.db \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key

ETCDCTL_API=3 etcdctl snapshot status /opt/snapshot.db -w table
```

**Tip CKA.** Los flags de certs: sácalos de `/etc/kubernetes/manifests/etcd.yaml`. `snapshot save` requiere endpoint y certs de cliente; `snapshot status`/`restore` no requieren endpoint (trabajan sobre el fichero). Verifica siempre con `snapshot status` que el backup no está corrupto.

### ETCDCTL and ETCDUTL

**Explicación.** Cambio importante en etcd reciente: **`etcdctl snapshot restore` está DEPRECADO** a favor de **`etcdutl snapshot restore`** (operación offline sobre el fichero). En 2026, usa `etcdutl` para restaurar.

```bash
# RESTORE con etcdutl (recomendado 2026) -> restaura a un data-dir NUEVO
ETCDCTL_API=3 etcdutl snapshot restore /opt/snapshot.db \
  --data-dir=/var/lib/etcd-restore

# (forma antigua, aún puede aparecer)
ETCDCTL_API=3 etcdctl snapshot restore /opt/snapshot.db --data-dir=/var/lib/etcd-restore
```

Después, apunta etcd al nuevo data-dir editando el manifiesto:

```bash
# En /etc/kubernetes/manifests/etcd.yaml:
#  - cambia --data-dir a /var/lib/etcd-restore
#  - cambia el hostPath del volumen 'etcd-data' al nuevo directorio
# El kubelet recrea el static pod de etcd. Espera y verifica:
k get pods -A
```

**Tip CKA (crítico).** El restore **no** sobrescribe el data-dir en vivo: creas uno nuevo y rediriges el manifiesto (data-dir **y** volumen hostPath). Tras reiniciar etcd, el apiserver puede tardar en volver: paciencia y `crictl ps`. Distingue: **`etcdctl`** = operaciones online (save, member list, get/put); **`etcdutl`** = operaciones offline sobre ficheros (restore, defrag de fichero). Esta tarea (backup + restore de etcd) es de las más recurrentes y de alto peso.

**Preguntas típicas.** "Haz snapshot de etcd en /opt/x.db y restáuralo." Punto por punto: save → verificar → restore a nuevo dir → reapuntar manifiesto → validar clúster.

---

## Sección 7 - Security

### Kubernetes Security Primitives

**Explicación.** Capas de seguridad: **TLS** en toda comunicación de componentes; **Authentication** (¿quién eres?) → **Authorization** (¿qué puedes hacer?, normalmente RBAC) → **Admission Control** (políticas). Además: Secrets, SecurityContexts, NetworkPolicies, y (fuera de temario RBAC) Pod Security Admission.

**Tip CKA.** Interioriza el flujo authn → authz → admission: es el mapa mental para casi todo el dominio de seguridad.

### Authentication

**Explicación.** Kubernetes **no gestiona usuarios humanos como objetos**: no hay `kind: User`. Los usuarios se autentican por **certificados de cliente**, tokens (OIDC, bearer), o proxies de autenticación. Los **ServiceAccounts** sí son objetos (para procesos/Pods).

Estrategias: client certs (CN=usuario, O=grupo), static token file, OIDC, webhook.

**Tip CKA.** Si el examen dice "crea un usuario X", significa **generar un certificado de cliente** firmado por la CA del clúster y un kubeconfig (ver Certificates API + KubeConfig). No existe `kubectl create user`.

### TLS

**Explicación.** Todo el plano de control usa TLS mutuo. La **CA del clúster** (`/etc/kubernetes/pki/ca.crt`, `ca.key`) firma los certificados de servidor (apiserver) y cliente (kubelets, admin, controller-manager, scheduler). etcd tiene su **propia CA** (`/etc/kubernetes/pki/etcd/`).

Certificados típicos:

- Servidor: `apiserver.crt`, `etcd/server.crt`.
- Cliente: `apiserver-kubelet-client.crt`, `admin.conf`.
- Claves de firma de ServiceAccounts: `sa.key`/`sa.pub`.

Inspección:

```bash
openssl x509 -in /etc/kubernetes/pki/apiserver.crt -text -noout
# Comprueba fechas (Validity), CN, SAN, Issuer
kubeadm certs check-expiration
```

**Tip CKA.** Troubleshooting frecuente: **certificado caducado**. `kubeadm certs check-expiration` y `kubeadm certs renew all`. Para leer un cert: `openssl x509 -in <file> -text -noout` y mira `Subject` (CN=usuario, O=grupo) e `Issuer` (quién lo firmó → debe ser la CA correcta).

### Certificates API

**Explicación.** Para dar acceso a un nuevo usuario sin tocar ficheros manualmente, se usa el flujo **CertificateSigningRequest (CSR)**: el usuario genera clave + CSR, tú creas un objeto `CertificateSigningRequest`, lo **apruebas**, y el controller-manager lo firma con la CA del clúster.

```bash
# 1. (Usuario) genera clave y CSR
openssl genrsa -out juan.key 2048
openssl req -new -key juan.key -out juan.csr -subj "/CN=juan/O=dev"
# 2. Codifica el CSR en base64 (sin saltos)
cat juan.csr | base64 -w 0
```

```yaml
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata: {name: juan}
spec:
  request: <BASE64_DEL_CSR>
  signerName: kubernetes.io/kube-apiserver-client
  usages: ["client auth"]
```

```bash
k apply -f csr.yaml
k get csr
k certificate approve juan
k get csr juan -o jsonpath='{.status.certificate}' | base64 -d > juan.crt
```

**Tip CKA.** El `request` va en **base64 del PEM** (usa `base64 -w 0` para evitar saltos). `signerName` debe ser `kubernetes.io/kube-apiserver-client` para clientes. Aprobar = `kubectl certificate approve`; rechazar = `deny`. Tras firmar, das al usuario un kubeconfig con su cert/key y luego bindings RBAC.

**Preguntas típicas.** Aprobar un CSR pendiente; crear un CSR para un nuevo usuario.

### KubeConfig

**Explicación.** Fichero (`~/.kube/config`) con tres bloques: **clusters** (endpoint + CA), **users** (credenciales) y **contexts** (cluster + user + namespace). El *current-context* define a qué apuntas.

```bash
k config view
k config get-contexts
k config use-context <ctx>
k config set-context --current --namespace=dev
k config current-context
```

**Tip CKA.** En el examen **cada tarea trae su `use-context`**: ejecútalo siempre primero. Para dar acceso a un usuario: `kubectl config set-credentials`, `set-cluster`, `set-context`. Estructura: cluster (CA + server), user (client-cert/key o token), context (los une + namespace).

### API Groups

**Explicación.** La API se organiza en grupos. **Core group** (`/api/v1`): Pods, Services, Nodes, ConfigMaps, Secrets, PV/PVC (grupo `""` en RBAC). **Named groups** (`/apis/<grupo>/<versión>`): `apps` (Deployments, DaemonSets), `batch` (Jobs), `rbac.authorization.k8s.io`, `networking.k8s.io`, `storage.k8s.io`, `gateway.networking.k8s.io`.

```bash
k api-resources                       # recurso -> grupo, versión, namespaced?
k api-versions
k explain deployment                  # muestra el group/version
```

**Tip CKA.** Al escribir Roles RBAC, `apiGroups: [""]` es el **core group** (Pods, Services…), `apiGroups: ["apps"]` para Deployments. Equivocarte de grupo hace que el Role no aplique. `kubectl api-resources` te dice el grupo de cada recurso.

### Authorization

**Explicación.** Tras autenticarte, el apiserver decide si puedes con uno o varios modos: **RBAC** (el principal), **Node** (autoriza a kubelets), **ABAC** (obsoleto), **Webhook** (externo). Flag `--authorization-mode=Node,RBAC`. Se evalúan en orden; basta que **uno permita**.

```bash
k auth can-i create deployments -n dev
k auth can-i delete pods --as juan -n dev     # impersonar para probar
k auth can-i '*' '*' --as system:serviceaccount:dev:builder
```

**Tip CKA.** `kubectl auth can-i --as <user>` es tu herramienta para **verificar** que un binding funciona. Node authorizer + NodeRestriction limitan lo que un kubelet puede modificar (solo sus propios objetos).

### RBAC - Role Based Access Controls

**Explicación.** **Role** (permisos, namespaced) + **RoleBinding** (asigna el Role a sujetos: users, groups, ServiceAccounts, dentro de un namespace). Permisos aditivos (deny implícito, no hay reglas de negación).

```bash
k create role dev-reader --verb=get,list,watch --resource=pods,deployments -n dev
k create rolebinding dev-reader-bind --role=dev-reader --user=juan -n dev
# a un ServiceAccount:
k create rolebinding sa-bind --role=dev-reader --serviceaccount=dev:builder -n dev
```

```yaml
rules:
- apiGroups: [""]           # core
  resources: ["pods"]
  verbs: ["get","list","watch"]
  resourceNames: ["pod-especifico"]   # opcional, restringe a recursos concretos
```

**Tip CKA.** Verbos: `get, list, watch, create, update, patch, delete, deletecollection`. Recuerda el `apiGroups` correcto. Verifica con `auth can-i --as`. Un fallo típico: dar `get pods` pero la app necesita `list` → añade el verbo. `resourceNames` limita a objetos con nombre concreto (pero no funciona con `list/create`).

**Preguntas típicas.** Crear Role+RoleBinding para que un usuario/SA haga X en un namespace. Muy frecuente.

### Cluster Roles

**Explicación.** **ClusterRole** (permisos a nivel de clúster o sobre recursos no-namespaced: nodes, PV, namespaces) + **ClusterRoleBinding** (aplica en todo el clúster). Un ClusterRole también puede reutilizarse con un RoleBinding para limitarlo a un namespace.

```bash
k create clusterrole node-reader --verb=get,list,watch --resource=nodes
k create clusterrolebinding node-reader-bind --clusterrole=node-reader --user=juan
```

**Tip CKA.** Recursos **cluster-scoped** (nodes, persistentvolumes, namespaces, clusterroles) **requieren ClusterRole** — un Role normal no puede darles acceso. Truco útil: un ClusterRole + RoleBinding limita permisos amplios a un solo namespace sin duplicar reglas. ClusterRoles agregados (`aggregationRule`) combinan varios por labels.

### Service Accounts

**Explicación.** Identidad para **procesos/Pods** (no humanos). Cada namespace tiene un `default` SA. Los Pods montan su token para hablar con la API. Desde 1.24+ los tokens son **efímeros** (proyectados, con expiración) y **no se crea Secret automáticamente**.

```bash
k create serviceaccount builder -n dev
# Token de corta duración:
k create token builder -n dev
# Secret de token de larga duración (solo si lo necesitas explícitamente):
```

```yaml
# En el Pod:
spec:
  serviceAccountName: builder
  automountServiceAccountToken: false   # buena práctica si no usa la API
```

**Tip CKA.** Cambio importante (1.24): `kubectl create token <sa>` genera tokens; ya no hay Secret con token permanente por defecto. Para asignar un SA a un Pod: `spec.serviceAccountName`. Combina SA + Role/ClusterRole + Binding para dar permisos a una app. Sujeto en el binding: `system:serviceaccount:<ns>:<name>`.

**Preguntas típicas.** Crear un SA, asignarlo a un Pod/Deployment y darle RBAC concreto.

### Image Security

**Explicación.** Para registries privados se usa un **Secret tipo `docker-registry`** referenciado en `imagePullSecrets`.

```bash
k create secret docker-registry regcred \
  --docker-server=registry.example.com \
  --docker-username=user --docker-password=pass --docker-email=e@x.com
```

```yaml
spec:
  imagePullSecrets:
  - name: regcred
  containers:
  - name: app
    image: registry.example.com/app:1.0
```

**Tip CKA.** Nombre de imagen: `[registry/][usuario/]imagen[:tag]`. Sin registry → Docker Hub. Sin tag → `latest`. El `imagePullSecrets` va a nivel de Pod (o se adjunta al SA para todos sus Pods). Error `ImagePullBackOff` puede ser: imagen inexistente, tag mal, o falta de credenciales.

### Security Contexts

**Explicación.** Definen privilegios y controles de acceso a nivel de Pod o contenedor: `runAsUser`, `runAsGroup`, `runAsNonRoot`, `fsGroup`, `capabilities` (add/drop), `readOnlyRootFilesystem`, `allowPrivilegeEscalation`, `privileged`, `seccompProfile`.

```yaml
spec:
  securityContext:            # a nivel Pod
    runAsUser: 1000
    fsGroup: 2000
  containers:
  - name: app
    securityContext:          # a nivel contenedor (prevalece)
      runAsNonRoot: true
      allowPrivilegeEscalation: false
      capabilities:
        add: ["NET_ADMIN"]
        drop: ["ALL"]
      readOnlyRootFilesystem: true
```

**Tip CKA.** El contexto de **contenedor sobreescribe** al de Pod. `capabilities` solo aplica a contenedor. Preguntas: correr como usuario no-root, añadir/quitar capabilities, sistema de ficheros de solo lectura. Relacionado (2026): **Pod Security Admission** con labels `pod-security.kubernetes.io/enforce=restricted` en el namespace.

### Network Policy

**Explicación.** Firewall L3/L4 para Pods. Por defecto **todo el tráfico está permitido**; una NetworkPolicy que seleccione Pods hace que esos Pods pasen a **default-deny** para la dirección declarada (ingress y/o egress) y solo se permita lo listado. **Requiere un CNI que las implemente** (Calico, Cilium; **Flannel NO** por sí solo).

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata: {name: allow-frontend, namespace: prod}
spec:
  podSelector:
    matchLabels: {app: db}
  policyTypes: ["Ingress"]
  ingress:
  - from:
    - podSelector: {matchLabels: {app: frontend}}
      namespaceSelector: {matchLabels: {env: prod}}
    ports:
    - {protocol: TCP, port: 5432}
```

**Tip CKA (matices que suspenden).**

- `podSelector: {}` = **todos** los Pods del namespace. `{}` vacío en `from` = cualquier origen.
- **Cuidado con la coma/guion**: `podSelector` y `namespaceSelector` en el **mismo** elemento de `from` (mismo guion) = AND (Pod frontend **en** ns prod). En elementos separados (dos guiones) = OR.
- Declarar `policyTypes: [Egress]` sin reglas egress = **bloquea todo el egreso** (incluido DNS → apps rotas). Recuerda permitir DNS (puerto 53 a kube-system) en políticas egress.
- Las políticas son **aditivas** (unión de todo lo permitido); no hay negación.

**Preguntas típicas.** Crear una política que permita tráfico solo desde ciertos Pods/namespaces a un puerto. Copia la plantilla de los docs y ajusta selectores.

### Kubectx and Kubens

**Explicación.** Utilidades de terceros: **`kubectx`** cambia de contexto y **`kubens`** de namespace rápidamente. No siempre están en el examen.

```bash
kubectx                 # lista/cambia contexto
kubens dev              # cambia namespace por defecto
```

**Tip CKA.** No dependas de ellas: el examen garantiza `kubectl config use-context` y `-n`. Si están, aceleran; si no, usa kubectl nativo. No pierdas tiempo instalándolas.

---

## Sección 8 - Storage

### Storage in Docker

**Explicación.** Contexto histórico: el almacenamiento de contenedores se organiza en **capas** (imagen inmutable + capa writable efímera) gestionadas por storage drivers (overlay2). Los datos de la capa writable **mueren con el contenedor**. De ahí la necesidad de **volúmenes** para persistir. En Kubernetes esto se abstrae vía CSI.

**Tip CKA.** Concepto de fondo. Lo importante: el filesystem del contenedor es efímero; para persistir necesitas volúmenes.

### CSI - Container Storage Interface

**Explicación.** Estándar que desacopla Kubernetes de los proveedores de almacenamiento. Los drivers CSI (EBS, Ceph, NFS, etc.) implementan una interfaz común (Create/Delete/Publish Volume). Sustituyó a los *in-tree* plugins. Habilita **aprovisionamiento dinámico** vía StorageClass.

**Tip CKA.** Concepto: CSI = interfaz estándar; cada backend trae su driver. No suele pedir instalar un driver, pero sí entender que la StorageClass referencia un `provisioner` CSI.

### Volumes

**Explicación.** Un `volume` da almacenamiento a los contenedores de un Pod, con ciclo de vida ligado (según tipo) al Pod. Tipos: **emptyDir** (efímero, vida del Pod), **hostPath** (directorio del nodo — peligroso, solo casos concretos), **configMap/secret** (inyección), **persistentVolumeClaim** (persistente vía PV), y drivers CSI.

```yaml
volumes:
- name: cache
  emptyDir: {}
- name: host-logs
  hostPath: {path: /var/log, type: Directory}
```

**Tip CKA.** `emptyDir` para compartir datos entre contenedores del mismo Pod (multi-container). `hostPath` para acceder a ficheros del nodo (p.ej. static pods, o troubleshooting). Para persistencia real y portable → PVC.

### Persistent Volumes

**Explicación.** **PV** = recurso de almacenamiento del clúster (cluster-scoped), aprovisionado por admin (estático) o dinámicamente. Define capacidad, `accessModes`, `persistentVolumeReclaimPolicy` y el backend.

**Access modes:** `ReadWriteOnce` (RWO, un nodo), `ReadOnlyMany` (ROX), `ReadWriteMany` (RWX, varios nodos), `ReadWriteOncePod` (RWOP, un solo Pod).

**Reclaim policy:** `Retain` (conserva datos tras liberar el PVC — requiere limpieza manual), `Delete` (borra el volumen), `Recycle` (obsoleto).

```yaml
apiVersion: v1
kind: PersistentVolume
metadata: {name: pv-1}
spec:
  capacity: {storage: 1Gi}
  accessModes: ["ReadWriteOnce"]
  persistentVolumeReclaimPolicy: Retain
  storageClassName: manual
  hostPath: {path: /mnt/data}
```

**Tip CKA.** El binding PV↔PVC casa por `accessModes`, `storageClassName` y capacidad (el PV debe ser ≥ lo pedido). Estados del PV: Available → Bound → Released → Failed.

### Persistent Volume Claims

**Explicación.** **PVC** = solicitud de almacenamiento (namespaced) que un Pod monta. Kubernetes casa el PVC con un PV compatible (o lo provisiona dinámicamente vía StorageClass).

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata: {name: data-pvc}
spec:
  accessModes: ["ReadWriteOnce"]
  resources: {requests: {storage: 500Mi}}
  storageClassName: manual
```

```yaml
# En el Pod:
volumes:
- name: data
  persistentVolumeClaim: {claimName: data-pvc}
```

**Tip CKA.** Si el PVC queda **`Pending`**: no hay PV compatible (mira accessModes/size/storageClass) o no hay StorageClass para provisión dinámica. `storageClassName: ""` fuerza binding estático (sin dinámico). Un PVC en uso por un Pod no se borra hasta que el Pod desaparece (protección). Diagnóstico: `kubectl describe pvc`.

**Preguntas típicas.** Crear PV + PVC + montarlo en un Pod; diagnosticar un PVC Pending.

### Storage Class

**Explicación.** Habilita **aprovisionamiento dinámico**: cuando un PVC referencia una StorageClass, se crea el PV automáticamente vía el `provisioner`. Parámetros clave: `provisioner`, `reclaimPolicy`, `volumeBindingMode`, `allowVolumeExpansion`.

**`volumeBindingMode`:** `Immediate` (provisiona al crear el PVC) vs **`WaitForFirstConsumer`** (espera a que un Pod use el PVC — importante para topología/zonas: crea el volumen en la zona del Pod).

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: fast
  annotations:
    storageclass.kubernetes.io/is-default-class: "true"
provisioner: ebs.csi.aws.com
reclaimPolicy: Delete
volumeBindingMode: WaitForFirstConsumer
allowVolumeExpansion: true
```

**Tip CKA.** La **default StorageClass** (por la annotation) se usa cuando el PVC no especifica una. `allowVolumeExpansion: true` permite ampliar el PVC editando `resources.requests.storage`. `WaitForFirstConsumer` evita PVs en la zona equivocada. Pregunta típica: crear una StorageClass con `WaitForFirstConsumer` o marcar una como default.

---

## Sección 9 - Networking

### Pre-requisite Switching, Routing, Gateways

**Explicación.** Fundamentos Linux que Kubernetes usa por debajo.

**Switch** conecta hosts en la misma red L2.

**Router** conecta redes distintas.

**Gateway** = ruta hacia otras redes (default gateway).

```bash
ip link                    # interfaces
ip addr add 192.168.1.10/24 dev eth0
ip route                   # tabla de rutas
ip route add 192.168.2.0/24 via 192.168.1.1
cat /proc/sys/net/ipv4/ip_forward   # 1 = reenvío habilitado (necesario en nodos)
```

**Tip CKA.** Comandos `ip` para diagnosticar conectividad de nodos. `ip_forward=1` es requisito para que los nodos enruten tráfico de Pods.

### Pre-requisite DNS

**Explicación.** Resolución nombre→IP. Ficheros: `/etc/hosts` (estático), `/etc/resolv.conf` (servidores DNS, `nameserver`, `search`, `ndots`). Registros: A/AAAA, CNAME.

```bash
cat /etc/resolv.conf
nslookup kubernetes.default
dig kubernetes.default.svc.cluster.local
```

**Tip CKA.** En un Pod, `/etc/resolv.conf` apunta al Service de CoreDNS y trae los `search` domains del namespace. `ndots:5` explica por qué nombres cortos se resuelven dentro del clúster.

### Pre-requisite CoreDNS

**Explicación.** Servidor DNS por plugins. Config en un **Corefile**. En Kubernetes corre como Deployment en kube-system y usa el plugin `kubernetes` para resolver Services y Pods.

**Tip CKA.** El Corefile se monta desde el ConfigMap `coredns`. Conocer que `forward . /etc/resolv.conf` reenvía lo externo al DNS del host.

### Pre-requisite Network Namespaces

**Explicación.** Aislamiento de red del kernel: cada namespace tiene sus interfaces, rutas y reglas. Un Pod = un network namespace compartido por sus contenedores (de ahí la IP única y `localhost`). Se conectan al host mediante **veth pairs** y un **bridge**.

```bash
ip netns list
ip netns exec <ns> ip addr
```

**Tip CKA.** Base conceptual de por qué los contenedores de un Pod comparten red. Rara vez comandos directos, pero explica el modelo.

### Pre-requisite Docker Networking

**Explicación.** Modos: **bridge** (default, NAT vía docker0), **host** (sin aislamiento), **none**. Kubernetes no usa el modelo de Docker sino **CNI**, pero el concepto de bridge + veth es análogo.

**Tip CKA.** Contexto. Lo relevante es el salto a CNI.

### Pre-requisite CNI - Container Networking Interface

**Explicación.** Estándar que define cómo se configura la red de un contenedor: el runtime invoca un **plugin CNI** (binario en `/opt/cni/bin`, config en `/etc/cni/net.d/`) para asignar IP y conectar el Pod a la red. Kubernetes exige un plugin CNI; sin él los nodos quedan `NotReady`.

**Tip CKA.** Si los nodos están `NotReady` y `kubectl describe node` dice `NetworkPluginNotReady` / `cni config uninitialized`, falta instalar/reparar el CNI. Ficheros clave: `/etc/cni/net.d/`.

### Cluster Networking

**Explicación.** Requisitos de red de los nodos: hostnames únicos, MAC/product_uuid únicos, y **puertos abiertos**. Control plane: **6443** (apiserver), **2379-2380** (etcd), **10250** (kubelet API), **10259** (scheduler), **10257** (controller-manager). Workers: **10250** (kubelet), **30000-32767** (NodePort).

**Tip CKA.** Memoriza 6443 (apiserver) y 10250 (kubelet). Troubleshooting: `netstat -tulpn | grep <puerto>` o `ss -tulpn` para ver qué escucha. Un nodo que no une el clúster puede tener un firewall bloqueando 6443/10250.

### Pod Networking

**Explicación.** El **modelo de red de Kubernetes** exige: todo Pod tiene IP propia; todos los Pods se comunican **sin NAT** entre sí (en cualquier nodo); los agentes del nodo alcanzan a todos los Pods. El CNI implementa esto (overlay como VXLAN, o enrutado como Calico BGP).

**Tip CKA.** Concepto examinable: "flat network, sin NAT entre Pods". El rango de IPs de Pods es el `--pod-network-cidr` (kubeadm) / `--cluster-cidr`.

### CNI in Kubernetes

**Explicación.** El kubelet, al crear un Pod, llama al plugin CNI configurado. Plugins comunes: **Calico** (policy + BGP/overlay), **Cilium** (eBPF, policy L7), **Flannel** (overlay simple, **sin NetworkPolicy**), **Weave**. Se instalan como DaemonSet.

```bash
ls /etc/cni/net.d/
ls /opt/cni/bin/
k get pods -n kube-system   # ver el DaemonSet del CNI (calico-node, cilium...)
```

**Tip CKA.** Si necesitas NetworkPolicy, el CNI debe soportarlas (Flannel no). El CNI se despliega con `kubectl apply -f <manifiesto>`. Diagnóstico de red parte por comprobar que los Pods del CNI están Running.

### Service Networking

**Explicación.** Los Services tienen un **ClusterIP virtual** del rango `--service-cluster-ip-range`. **kube-proxy** programa iptables/IPVS para DNAT del VIP a un endpoint (Pod) real. Los endpoints se mantienen en **EndpointSlices** según el selector del Service.

```bash
k get svc
k get endpoints <svc>
k get endpointslices
iptables -t nat -L | grep <clusterip>   # ver reglas (modo iptables)
```

**Tip CKA.** Flujo de fallo: Service sin tráfico → revisa `endpoints` (¿vacío? selector mal o Pods no Ready) → kube-proxy (¿DaemonSet Running?) → NetworkPolicy que bloquee. NodePort: 30000-32767. El VIP no responde a ping (no es una interfaz real).

### DNS in Kubernetes

**Explicación.** CoreDNS da nombres a los Services:

- Service: `<svc>.<ns>.svc.cluster.local` → ClusterIP.
- Headless: devuelve las IPs de los Pods.
- Pod (raro): `<ip-con-guiones>.<ns>.pod.cluster.local`.

Dentro del mismo namespace basta `<svc>`; entre namespaces `<svc>.<ns>`.

```bash
k run test --image=busybox:1.28 --rm -it --restart=Never -- nslookup <svc>.<ns>
```

**Tip CKA.** Usa `busybox:1.28` para `nslookup` (versiones nuevas tienen nslookup roto). El `search` de resolv.conf permite nombres cortos. Formato FQDN completo es examinable.

### CoreDNS in Kubernetes

**Explicación.** Deployment `coredns` en kube-system + Service `kube-dns` (ClusterIP fijo, normalmente `.10` del rango de services). Configurado por el ConfigMap `coredns` (Corefile con el plugin `kubernetes cluster.local`).

```bash
k -n kube-system get deploy coredns
k -n kube-system get cm coredns -o yaml
k -n kube-system get svc kube-dns
```

**Tip CKA.** Si la resolución falla en todo el clúster: revisa que los Pods de CoreDNS están Running, el Service `kube-dns` tiene endpoints, y el `/etc/resolv.conf` de los Pods apunta a su ClusterIP. Editar el Corefile (ConfigMap) para añadir forwards/stubs es una tarea posible.

### Ingress

**Explicación.** Enruta tráfico HTTP/HTTPS externo hacia Services según host/path (L7). Necesita un **Ingress Controller** (nginx, Traefik, HAProxy) desplegado; el objeto `Ingress` solo son reglas. Se asocia a una **IngressClass**.

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: web
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /
spec:
  ingressClassName: nginx
  rules:
  - host: app.example.com
    http:
      paths:
      - path: /shop
        pathType: Prefix
        backend:
          service: {name: shop-svc, port: {number: 80}}
```

**Tip CKA.** `pathType`: `Prefix` (por segmentos), `Exact`, `ImplementationSpecific`. Sin un controller, el Ingress no hace nada. `rewrite-target` es annotation específica del controller. Genera el YAML con `k create ingress web --rule="host/path=svc:port"`.

**Preguntas típicas.** Crear un Ingress con reglas host/path apuntando a Services concretos.

### Gateway API

**Explicación.** Sucesor de Ingress (GA reciente, **en el temario 2026**). Más expresivo y con **separación de roles**: **GatewayClass** (infra, la define el proveedor), **Gateway** (el admin de clúster define listeners/puertos), **HTTPRoute/TCPRoute** (los devs definen el enrutado). Recursos del grupo `gateway.networking.k8s.io`.

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata: {name: web-gw}
spec:
  gatewayClassName: nginx
  listeners:
  - name: http
    protocol: HTTP
    port: 80
---
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata: {name: app-route}
spec:
  parentRefs: [{name: web-gw}]
  hostnames: ["app.example.com"]
  rules:
  - matches: [{path: {type: PathPrefix, value: /shop}}]
    backendRefs: [{name: shop-svc, port: 80}]
```

**Tip CKA.** Entiende la jerarquía **GatewayClass → Gateway → HTTPRoute** y el papel de cada rol. Un HTTPRoute se enlaza a un Gateway vía `parentRefs`. Ventajas sobre Ingress: portable, tipado, multi-protocolo, sin depender de annotations propietarias. Los CRDs de Gateway API se instalan aparte (pueden ya estar en el clúster del examen).

**Preguntas típicas.** Crear un Gateway + HTTPRoute que enrute un host/path a un Service; migrar un Ingress a Gateway API.

---

## Sección 10 - Design and Install a Kubernetes Cluster

### Design a Kubernetes Cluster

**Explicación.** Decisiones de diseño: propósito (dev/prod), on-prem vs cloud, nº de nodos, HA del control plane, elección de CNI/CRI, tamaño de etcd. Regla: control plane en nodos dedicados; separar etcd si la escala lo exige.

**Tip CKA.** Más conceptual. Conoce el trade-off entre **stacked etcd** (etcd junto al control plane, más simple) y **external etcd** (etcd separado, más resiliente, más máquinas).

### Choosing Kubernetes Infrastructure

**Explicación.** Opciones: **minikube/kind** (local, un nodo/contenedores), **kubeadm** (bootstrap manual, lo del examen), distros gestionadas (**EKS/GKE/AKS**), o distros como k3s/OpenShift. En cloud el control plane suele ser gestionado.

**Tip CKA.** El examen es **kubeadm** sobre VMs. Domina kubeadm, no las gestionadas.

### Configure High Availability (HA)

**Explicación.** HA del control plane = **múltiples nodos control-plane** (impar, típicamente 3) tras un **load balancer** que expone un VIP:6443. Cada nodo corre apiserver (stateless, activo-activo), scheduler y controller-manager (activo-pasivo vía **leader election**).

**Tip CKA.** apiserver es activo-activo (el LB reparte). scheduler y controller-manager usan `--leader-elect=true`: solo uno actúa a la vez. El LB (haproxy/keepalived o cloud LB) es imprescindible delante de los apiservers.

### ETCD in HA

**Explicación.** etcd usa Raft y necesita **quórum** (mayoría). Con N miembros tolera `(N-1)/2` fallos. Por eso **número impar**: 3 tolera 1, 5 tolera 2. Un número par no mejora la tolerancia y aumenta el riesgo de partición.

Topologías: **stacked** (etcd en cada control-plane) o **external** (clúster etcd dedicado).

**Tip CKA.** Pregunta clásica: "con 5 miembros, ¿cuántos fallos tolera?" → 2 (necesita 3 para quórum). "¿Por qué impar?" → evita empates/split-brain sin ganar tolerancia. Nunca dos miembros: pierdes disponibilidad al caer uno.

---

## Sección 11 - Install Kubernetes with Kubeadm

### Deployment with Kubeadm

**Explicación.** Flujo de bootstrap manual (tu lab `dgarcred-aws-cka-lab` es exactamente esto):

**En todos los nodos (prerrequisitos):**

```bash
# 1. Swap off (obligatorio)
swapoff -a && sed -i '/swap/d' /etc/fstab
# 2. Módulos y sysctl para el bridge/forwarding
modprobe overlay && modprobe br_netfilter
cat <<EOF >/etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables = 1
net.ipv4.ip_forward = 1
EOF
sysctl --system
# 3. Instalar containerd, kubeadm, kubelet, kubectl (repos pkgs.k8s.io)
```

**En el control plane:**

```bash
kubeadm init --pod-network-cidr=10.244.0.0/16 --apiserver-advertise-address=<IP>
# Configurar kubeconfig del admin
mkdir -p $HOME/.kube && cp /etc/kubernetes/admin.conf $HOME/.kube/config
# Instalar CNI (p.ej. Calico/Flannel)
kubectl apply -f <cni.yaml>
```

**En los workers:**

```bash
kubeadm join <control-plane-ip>:6443 --token <token> --discovery-token-ca-cert-hash sha256:<hash>
# Si perdiste el comando:
kubeadm token create --print-join-command   # (en el control plane)
```

**Tip CKA.** Puntos que fallan: **swap encendido** (kubeadm init falla), `br_netfilter` no cargado, CNI no instalado (nodos NotReady), y perder el `join command` (regénéralo con `kubeadm token create --print-join-command`). El `--pod-network-cidr` debe casar con el CNI (Flannel espera 10.244.0.0/16). En tu lab dejaste los pasos de kubeadm manuales a propósito: practica `init`, `join`, instalar CNI y romper/arreglar cada prerrequisito.

**Preguntas típicas.** Menos probable que te pidan un `init` completo (lleva tiempo), pero sí unir un worker o arreglar un bootstrap roto (swap, sysctl, token, CNI).

---

## Sección 12 - Helm Basics

### Helm Introduction

**Explicación.** Gestor de paquetes de Kubernetes. Empaqueta manifiestos parametrizables (**charts**) y gestiona su ciclo de vida como **releases**. **Helm 3** eliminó Tiller: opera cliente-side con las credenciales de tu kubeconfig, guardando el estado de cada release como Secrets en el namespace. **En el temario 2026.**

**Tip CKA.** No memorices sintaxis exhaustiva; sí los comandos básicos y el modelo chart→values→release. Docs `helm.sh/docs` permitidos en examen.

### Helm Components

**Explicación.** **Chart** (paquete: `Chart.yaml`, `values.yaml`, `templates/`), **Release** (instancia instalada de un chart), **Repository** (colección de charts), **Values** (parámetros que sobreescriben defaults del chart).

**Tip CKA.** `Chart.yaml` = metadatos/versión. `values.yaml` = defaults. `templates/` = manifiestos con Go templating (`{{ .Values.x }}`).

### Helm Charts

**Explicación.** Estructura:

```text
mychart/
  Chart.yaml        # nombre, versión, appVersion
  values.yaml       # valores por defecto
  templates/        # manifiestos plantillados
  charts/           # subcharts (dependencias)
```

**Tip CKA.** `helm create <name>` genera el esqueleto. `appVersion` (versión de la app) ≠ `version` (versión del chart).

### Working with Helm

**Explicación.** Comandos esenciales:

```bash
helm repo add bitnami https://charts.bitnami.com/bitnami
helm repo update
helm search repo nginx
helm install myrelease bitnami/nginx --namespace web --create-namespace
helm install myrelease bitnami/nginx --set service.type=NodePort
helm install myrelease bitnami/nginx -f custom-values.yaml
helm list -A
helm status myrelease
helm get values myrelease
```

**Tip CKA.** `--set` (override puntual) vs `-f values.yaml` (fichero). `helm template <chart>` renderiza sin instalar (útil para inspeccionar). `--dry-run` simula.

### Lifecycle Management with Helm

**Explicación.** Ciclo de vida de una release:

```bash
helm upgrade myrelease bitnami/nginx --set replicaCount=3
helm rollback myrelease 1          # a la revisión 1
helm history myrelease
helm uninstall myrelease
```

**Tip CKA.** Helm mantiene **historial de revisiones** por release → rollback nativo (paralelo al de Deployments pero a nivel de release completa). `helm upgrade --install` (idempotente: instala si no existe). Distingue release revision (Helm) de Deployment revision (ReplicaSets).

---

## Sección 13 - Kustomize Basics

### Kustomize Problem Statement and Ideology

**Explicación.** Gestiona variaciones de manifiestos **sin plantillas ni lenguaje nuevo**: partes de YAML plano (**base**) y aplicas **overlays** (parches declarativos) por entorno (dev/staging/prod). Filosofía: *template-free*, todo es YAML válido. Integrado en kubectl (`-k`).

**Tip CKA.** Idea central: base común + overlays que parchean. Sin `{{ }}`, a diferencia de Helm.

### Kustomize vs Helm

**Explicación.**

- **Helm**: templating imperativo con variables, packaging/distribución, releases y rollbacks. Mejor para distribuir apps de terceros.
- **Kustomize**: overlays declarativos sin variables, nativo en kubectl. Mejor para gestionar TUS manifiestos por entorno.

**Tip CKA.** No son excluyentes (Helm puede post-renderizar con Kustomize). Para el examen: reconoce cuándo cada uno y la mecánica base/overlay de Kustomize. (En tu stack GitOps con ArgoCD ambos aplican; en el examen es más mecánico.)

### Installation/Setup

**Explicación.** Viene **integrado en kubectl**: `kubectl apply -k <dir>` y `kubectl kustomize <dir>` (renderiza). El binario standalone `kustomize` tiene features más nuevas, pero el de kubectl basta.

```bash
kubectl kustomize ./overlays/prod    # renderiza a stdout
kubectl apply -k ./overlays/prod     # renderiza y aplica
```

**Tip CKA.** Recuerda la flag `-k` (no `-f`). `kubectl kustomize` para ver el resultado antes de aplicar.

### The kustomization.yaml file

**Explicación.** Fichero central que declara qué recursos incluir y qué transformaciones aplicar.

```yaml
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- service.yaml
namespace: dev
namePrefix: dev-
commonLabels: {env: dev}
images:
- name: nginx
  newTag: "1.27"
```

**Tip CKA.** `resources` lista los YAML a gestionar. El resto son transformers.

### Kustomize Output

**Explicación.** `kubectl kustomize <dir>` produce el YAML final combinado (base + transformaciones + parches). Inspecciónalo antes de aplicar.

**Tip CKA.** Ante la duda de qué generará un overlay, renderiza primero con `kubectl kustomize`.

### Kustomize ApiVersion & Kind

**Explicación.** Cada `kustomization.yaml` declara `apiVersion: kustomize.config.k8s.io/v1beta1` y `kind: Kustomization`. Es un recurso de Kustomize, no de la API de Kubernetes.

**Tip CKA.** No se aplica al clúster directamente; lo consume Kustomize.

### Managing Directories

**Explicación.** Estructura típica base/overlays:

```text
base/
  kustomization.yaml
  deployment.yaml
overlays/
  dev/    kustomization.yaml   # resources: [../../base] + parches
  prod/   kustomization.yaml
```

El overlay referencia la base en `resources`.

**Tip CKA.** El overlay incluye la base y le suma parches. `kubectl apply -k overlays/prod`.

### Common Transformers

**Explicación.** Modifican todos los recursos: `namePrefix`/`nameSuffix`, `namespace`, `commonLabels`, `commonAnnotations`, `replicas`.

```yaml
namePrefix: prod-
commonLabels: {team: platform}
replicas:
- name: web
  count: 5
```

**Tip CKA.** `commonLabels` afecta también a selectors → cuidado con recursos preexistentes. Práctico para aplicar labels/namespace en bloque.

### Image Transformers

**Explicación.** Cambia imágenes sin editar el Deployment:

```yaml
images:
- name: nginx
  newName: myregistry/nginx
  newTag: "1.27"
```

**Tip CKA.** Forma limpia de fijar tags por entorno (dev:latest, prod:1.27).

### Patches

**Explicación.** Dos estilos: **strategic merge** (fragmento YAML que se fusiona) y **JSON 6902** (operaciones add/replace/remove por path).

```yaml
patches:
- target: {kind: Deployment, name: web}
  patch: |-
    - op: replace
      path: /spec/replicas
      value: 4
```

**Tip CKA.** Strategic merge = das el trozo con el mismo nombre/kind y fusiona. JSON patch = op/path/value, preciso para cambios quirúrgicos.

### Overlays

**Explicación.** Un overlay = un `kustomization.yaml` que toma la base y aplica parches/transformers específicos de un entorno. Permite dev/staging/prod desde una base única.

**Tip CKA.** El patrón estrella de Kustomize. `resources: [../../base]` + `patches`.

### Components

**Explicación.** Piezas reutilizables (`kind: Component`) que encapsulan un conjunto de recursos+parches activables opcionalmente en varios overlays (p.ej. "habilitar TLS", "habilitar métricas").

```yaml
apiVersion: kustomize.config.k8s.io/v1alpha1
kind: Component
```

**Tip CKA.** Feature avanzada; conoce que existe para composición opcional (DRY entre overlays). Se referencia con `components:` en el kustomization.

---

## Sección 14 - Troubleshooting

> **Dominio de mayor peso (30%).** Aquí se gana o se pierde el examen. Método general: `kubectl get` (estado) → `kubectl describe` (Events) → `kubectl logs` (app) → nivel nodo (`journalctl`, `crictl`, `systemctl`). Trabaja de fuera hacia dentro.

### Application Failure

**Explicación.** Fallos de la carga de trabajo, no del clúster. Checklist de diagnóstico de arriba a abajo (servicio → pod → contenedor):

```bash
k get pods -o wide
k describe pod <pod>          # Events: scheduling, pull, mount, probes
k logs <pod> [-c <ctr>] [--previous]
k get svc,endpoints <svc>     # ¿el service tiene endpoints?
k exec -it <pod> -- sh        # probar conectividad interna
```

**Estados y causas típicas:**

- `Pending`: sin recursos, taint sin toleration, selector/affinity sin match, PVC Pending, o scheduler caído.
- `ImagePullBackOff`/`ErrImagePull`: imagen/tag inexistente o falta `imagePullSecret`.
- `CrashLoopBackOff`: la app arranca y muere → `k logs --previous`. Causa: config/env mala, comando erróneo, dependencia caída, liveness demasiado agresiva.
- `CreateContainerConfigError`: falta ConfigMap/Secret referenciado.
- `RunContainerError`: comando/entrypoint inválido.
- `0/1 Running` (Ready 0): readiness probe fallando → sin endpoints → Service sin tráfico.

**Tip CKA.** Cadena mental para "la app no responde": Service (selector, puerto, endpoints) → Pod (Ready, probes) → contenedor (logs, env, config) → NetworkPolicy. `--previous` es el as en la manga del CrashLoop. Verifica el **targetPort** del Service vs el `containerPort` real.

### Control Plane Failure

**Explicación.** Componentes del control plane caídos. Recuerda: en kubeadm son **static pods** (`/etc/kubernetes/manifests/`) y su kubelet los reinicia si el manifiesto es válido.

```bash
k get pods -n kube-system                    # apiserver, scheduler, controller-manager, etcd
k describe pod kube-apiserver-controlplane -n kube-system
# Si la API no responde (kubectl falla), baja a nivel nodo:
crictl ps -a | grep apiserver
crictl logs <container-id>
journalctl -u kubelet -f
# Revisa el manifiesto por errores de sintaxis/flags:
cat /etc/kubernetes/manifests/kube-apiserver.yaml
```

**Causas frecuentes:**

- Manifiesto YAML mal editado (indentación, flag erróneo) → el static pod no arranca.
- Certificado caducado (`kubeadm certs check-expiration`).
- etcd caído (apiserver no puede persistir).
- Recursos (disco lleno en /var/lib/etcd).

**Tip CKA.** Si `kubectl` no responde, el problema es apiserver o kubelet del control plane: usa `crictl` y `journalctl`. **Siempre copia el manifiesto a /tmp antes de tocarlo.** Un scheduler/controller-manager caído no tumba la API, pero deja Pods sin programar / sin reconciliar. Comprueba `--etcd-servers`, rutas de certs y volúmenes hostPath en el manifiesto.

### Worker Node Failure

**Explicación.** Nodo `NotReady`. El kubelet es el sospechoso número uno.

```bash
k get nodes
k describe node <node>          # Conditions: Ready, MemoryPressure, DiskPressure
# En el nodo (SSH):
systemctl status kubelet
journalctl -u kubelet -f
systemctl status containerd
cat /var/lib/kubelet/config.yaml
cat /etc/kubernetes/kubelet.conf
```

**Causas frecuentes:**

- kubelet parado/mal configurado → `systemctl restart kubelet`.
- Runtime (containerd) caído.
- Certificado del kubelet caducado o CA errónea en `kubelet.conf`.
- CNI no listo (`cni config uninitialized`).
- Disco lleno / swap encendido.
- El kubeconfig del kubelet apunta a un apiserver/puerto incorrecto.

**Tip CKA.** Secuencia: `describe node` (Conditions y Events) → SSH → `systemctl status kubelet` + `journalctl -u kubelet`. La mayoría se resuelve arrancando/reconfigurando el kubelet o el runtime. Tras arreglar: el nodo pasa a Ready en segundos.

### Network Troubleshooting

**Explicación.** Problemas de conectividad Pod-Pod, Pod-Service o DNS.

```bash
# CNI sano:
k get pods -n kube-system | grep -E 'calico|cilium|flannel|weave'
ls /etc/cni/net.d/
# DNS:
k -n kube-system get pods -l k8s-app=kube-dns
k -n kube-system get svc kube-dns
k run test --image=busybox:1.28 --rm -it --restart=Never -- nslookup kubernetes.default
# Service/endpoints:
k get endpoints <svc>
# kube-proxy:
k -n kube-system get ds kube-proxy
k -n kube-system logs <kube-proxy-pod>
```

**Causas frecuentes:**

- CNI Pods caídos → nodos NotReady / Pods sin IP.
- CoreDNS caído o Corefile mal → nada resuelve.
- Service sin endpoints (selector mal, Pods no Ready).
- kube-proxy caído → ClusterIPs no enrutan.
- NetworkPolicy demasiado restrictiva (egress sin DNS permitido).

**Tip CKA.** Aísla la capa: ¿falla DNS o IP directa? `nslookup` con `busybox:1.28`. ¿ClusterIP no responde pero Pod IP sí? → kube-proxy/endpoints. ¿Nada de red? → CNI. Recuerda el gotcha de NetworkPolicy egress bloqueando el puerto 53.

---

## Sección 15 - Other Topics

### JSON PATH

**Explicación.** Formato de salida para extraer campos concretos (imprescindible para tareas de "obtén X y guárdalo en fichero"). También `custom-columns` y `--sort-by`.

```bash
# JSONPath básico
k get pods -o jsonpath='{.items[0].metadata.name}'
k get pods -o jsonpath='{.items[*].metadata.name}'
k get nodes -o jsonpath='{.items[*].status.addresses[?(@.type=="InternalIP")].address}'
# Con saltos de línea y tabuladores:
k get pods -o jsonpath='{range .items[*]}{.metadata.name}{"\t"}{.status.phase}{"\n"}{end}'

# Custom columns
k get pods -o custom-columns=NAME:.metadata.name,STATUS:.status.phase

# Ordenar
k get pods --sort-by=.metadata.creationTimestamp
k get nodes --sort-by=.status.capacity.cpu
k get pv --sort-by=.spec.capacity.storage
```

**Tip CKA.** Escenarios reales: "guarda los nombres de nodos ordenados por CPU en /opt/x". Practica `range/end` y los filtros `[?(@.campo=="valor")]`. Para explorar la estructura: `k get pod <p> -o json | jq` (si jq está) o `k explain`. `--sort-by` acepta un JSONPath. Muchas de estas tareas valen poco peso pero son rápidas: cógelas.

**Preguntas típicas.** Extraer y ordenar campos, formatear salida, guardar en fichero. Suelen ser puntos "fáciles" si dominas la sintaxis.

---

## Sección 16 - Lightning Labs

**Explicación.** Mini-exámenes cronometrados del curso que simulan la presión real. No son teoría: son **drills**. Úsalos para medir velocidad, no solo corrección.

**Cómo aprovecharlos:**

- Cronométrate: objetivo ~5-6 min/tarea de media.
- Prohíbete escribir YAML a mano donde un imperativo + `$do` sirva.
- Tras cada lab, apunta qué te frenó (buscar en docs, recordar sintaxis) y crea un atajo/nota.
- Repite hasta que la mecánica sea muscular; en el examen no quieres *pensar* cómo, solo *qué*.

**Tip CKA.** Si un Lightning Lab te lleva mucho más del tiempo asignado, ese es tu punto débil real. Convierte cada fallo en una tarjeta de repaso. La velocidad se entrena, no se improvisa.

---

## Sección 17 - Mock Exams

### Estrategia general de simulacros

- **killer.sh (incluido, 2 sesiones):** más difícil que el examen real a propósito. Si rondas 70-90% en killer.sh, vas sobrado. Léete **todas** las soluciones, incluso las que acertaste: hay técnicas y atajos que no conocías.
- Haz los mocks en **condiciones de examen**: 2h de reloj, solo docs permitidos (`kubernetes.io`, `helm.sh`), sin pausas.
- Practica el **flujo de contexto**: `use-context` al inicio de cada tarea.

### Mock Exam 1

Enfoque sugerido: core concepts, scheduling, pods/deployments/services. Objetivo: cero errores en lo básico (crear/exponer/escalar). Cronométrate.

### Mock Exam 2

Enfoque: RBAC, storage (PV/PVC/StorageClass), networking (Services/Ingress/NetworkPolicy). Aquí aparecen los recursos de estructura tediosa → practica copiar plantillas de los docs rápido.

### Mock Exam 3

Enfoque: cluster maintenance (upgrade, etcd backup/restore) y troubleshooting. Las tareas de mayor peso y las que más tiempo consumen. Practica hasta que el backup/restore de etcd y el kubeadm upgrade te salgan sin dudar.

**Tip CKA.** Regla de los mocks: no repitas el simulacro entero hasta haber **entendido y reproducido** cada fallo. Repetir sin analizar solo memoriza respuestas, no construye habilidad.

---

## Sección 18 - Bonus Section

### FAQ and Certification Tips

**Logística del examen (2026):**

- Formato: 100% práctico, terminal remota, proctorizado. ~15-20 tareas, **2h**, corte **66%**.
- **Un reintento gratis** incluido si no apruebas.
- Incluye **2 sesiones de killer.sh** (actívalas cuando estés casi listo: expiran a los 36h de uso).
- Kubernetes ~v1.34/1.35 (verifica el `cncf/curriculum` vigente antes de examinarte).
- Docs permitidos: `kubernetes.io/docs`, `kubernetes.io/blog`, `helm.sh/docs`. Nada más.
- Copy-paste habilitado; `tmux` disponible.

**Los 10 tips de mayor ROI:**

1. **`use-context` en cada tarea.** El error nº1 es resolver en el clúster equivocado.
2. **`export do="--dry-run=client -o yaml"`** y genera todo con imperativos. No escribas YAML desde cero.
3. **Prioriza por peso.** Troubleshooting y Cluster Architecture primero; deja Storage para el final si vas justo.
4. **Marca y salta.** Ninguna tarea merece 15 min a la primera. Vuelve al final.
5. **Copia plantillas de los docs** para NetworkPolicy, PV/PVC, RBAC y Gateway API.
6. **Verifica siempre** lo que haces: `k get`, `k describe`, `curl`, `auth can-i`. El crédito es parcial: una tarea a medias bien encaminada puntúa.
7. **Antes de editar un manifiesto del control plane, `cp` a /tmp.** Romper el apiserver te bloquea todo.
8. **`kubectl explain --recursive`** en vez de ir a los docs para estructuras simples.
9. **Namespaces:** lee el ns de cada tarea, usa `-n` siempre.
10. **Domina el reloj con Lightning Labs y killer.sh.** La velocidad es la diferencia entre 60% y 80%.

**FAQ:**

- *¿Cuánto estudiar?* Con tu base (K8s/OpenShift, homelab K3s), 4-6 semanas de práctica intensa deberían bastar. Tu cuello de botella no es el conocimiento, es la **velocidad imperativa** y no sobre-pensar.
- *¿Validez?* Verifica en la Linux Foundation al inscribirte (el periodo de validez cambió recientemente; en 2026 suele indicarse 2 años).
- *¿Qué NO entra?* Prometheus/Grafana avanzado, service mesh, operadores de terceros, cloud-specific.
- *¿Merece la pena killer.sh?* Sí, es el mejor predictor. No te asustes si sacas 65% la primera vez: es más duro que el real.

**Tip final (para tu perfil).** Tu mayor riesgo aquí no es fallar por no saber, sino perder tiempo puliendo respuestas y dudando entre la solución "correcta" y la "elegante". En el CKA **ship > perfect**: resuelve, verifica, siguiente. Trátalo como un Lightning Lab de 2 horas.

---
