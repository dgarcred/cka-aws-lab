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

- **node-controller**: monitoriza continuamente el estado de los nodos y toma acciones cuando lo considera necesario. Utiliza al kube-apiserver para todo esto. Cada 5 segundos analiza el estado de los nodos, y se espera 40 segundos antes de marcar un nodo como *Unreachable*. Tras esto, espera 5 minutos antes de evictar pods: si tienen replicaset, los creará en los nodos sanos.

- **replication-controller**: monitoriza continuamente el estado de las réplicas de cada ReplicaSet, y se asegura de que siempre estén presentes ese número de pods. Si un pod muere, crea otro.

Cada tipo de objeto en Kubernetes tiene su propio Controller Manager (Deployments, PVCs, etc.), y todos se encuentran dentro del pod `kube-controller-manager`.

Si se instala sin kubeadm, se puede especificar el listado de controllers activos.

Se puede personalizar los timeouts definidos antes:

- **node-monitor-period=5s** (default) - cada cuanto tiempo se comprueba el estado de los nodos
- **node-monitor-grace-period=40s** (default) - cuantos segundos esperar antes de marcar el nodo como *Unreachable* tras detectar que está en NotReady
- **pod-eviction-timeout=5m0s** (default) - cuanto esperar antes de evictar pods de un nodo *Unreachable*.

Si se instala con kubeadm, se puede ver la configuración utilizada, en el archivo `/etc/kubernetes/manifests/kube-controller-manager.yaml`, y el pod en el namespace kube-system.

Si se instala sin kubeadm, analizar el servicio: `cat /etc/systemd/system/kube-controller-manager.service`

### Kube Scheduler

Solo es responsable de decidir en qué nodo va cada Pod. **NO** coloca los pods en los nodos: esto es trabajo del Kubelet.

El kubelet es el que crea los pods en los nodos.

Los pods se programan en los nodos en función de varios parámetros:

- recursos que requiera el pod.
- puede haber nodos en el clúster dedicados a ciertas aplicaciones.

El scheduler lleva a cabo dos fases para decidir cual es el mejor nodo para el pod:

1. **Filtración de Nodos**. En la primera fase el scheduler intenta filtrar los nodos en los que el pod no debe ser programado (insuficiencia de recursos, etc.)
2. **Rankeo de Nodos**. El scheduler hace un ranking de todos los nodos en los que si puede ser programado el pod por recursos suficientes, y elige el más adecuado para el pod, asignando una prioridad a cada uno de estos nodos del 0 al 10, basada en: cantidad de recursos que quedarán libres en el nodo después de colocar el pod: cuanta más cantidad, mejor puntuación. Es decir, lo pondrá en el nodo que más capacidad libre tenga después de colocarlo ahí.

Todos estos parámetros se pueden personalizar.

Si se instala manualmente: instalar binario, ejecutarlo como un servicio, configurar los argumentos.

Si se instala con kubeadm, las opciones se pueden mirar en: /etc/kubernetes/manifests/kube-scheduler.yaml

**Pregunta**. Si he instalado un clúster de kubernetes con kubeadm y tiene 3 master nodes, y quiero cambiar la configuración del kube-scheduler (por ejemplo) después de haber hecho la instalación, ¿tengo que editar el /etc/kubernetes/manifests/kube-scheduler.yaml de cada uno de los master nodes, o cómo se haría?

**Respuesta**. Sí, en un clúster creado con kubeadm, los componentes del control plane (kube-apiserver, kube-controller-manager, kube-scheduler y etcd) se ejecutan como Static Pods, cuyos manifiestos residen en /etc/kubernetes/manifests/. La solución sería: 1 hacer un backup del manifiesto actual. 2 modificar el yaml deseado en un control plane y verificar que el nuevo static pod arranca correctamente. 3 repetir con el resto de control planes.

---

**Nota**. En muchos entornos enterprise no se edita a mano: 1. Se mantiene un repositorio Git con las configuraciones personalizadas de yaml de cada componente del control plane. 2 Ansible aplica el mismo manifiesto a todos los control plane nodes. 3 Tras un upgrade de kubeadm, se reaplican automáticamente las personalizaciones. De esta forma: kubeadm sigue gestionando el clúster, y los cambios quedan versionados y reproducibles.

**Nota**. Idea de proyecto a realizar y publicar en LinkedIn después de obtener el CKA: Crear clúster kubernetes HA con 3 control planes y 3 workers, infaestructura provisionada mediante Terraform en AWS, Instalar y configurar kubernetes con kubeadm, personalizar todos los componentes del control plane, automatizar toda la instalación y configuración mediante Ansible. Simulación de upgrades del clúster con kubeadm + reaprovisionamiento de la configuración personalizada de los componentes del control plane, Backups del ETCD, Hardening y buenas prácticas de seguridad, Procedimientos de actualización y recuperación ante desastres.

**Resumen de mensaje para la publicación en LinkedIn**: Diseño e implementación de una plataforma Kubernetes Enterprise HA sobre AWS utilizando Terraform, Ansible y kubeadm. El proyecto incluye un control plane distribuido de 3 nodos, automatización completa de despliegue, configuración avanzada de componentes del control plane, GitOps con ArgoCD, observabilidad, seguridad y procedimientos operativos similares a los utilizados en entornos corporativos.

---

### Kubelet

En cada Nodo se encuentra el Kubelet. Es el primer punto de contacto entre el control plane y un worker node.

El kubelet en el worker node:

- Registra el nodo en el clúster.
- Crea Pods. Cuando recibe la orden de crear un Pod, se comunica con el Container Runtime Engine del worker node y este levanta el contenedor correspondiente.
- Monitoriza continuamente el estado del Nodo y de los Pods y se lo va informando al kube-apiserver.

Si se installa el clúster con kubeadm, **NO** se instala automáticamente el Kubelet, a diferencia de los componentes vistos hasta ahora: siempre hay que instalar el Kubelet manualmente.

Se verá más adelante cómo configurar Kubelets: arrancarlos, configuraciones, TLS, etc.

### Kube Proxy

Dentro de un clúster de kubernetes, cada Pod puede alcanzar a cada uno de los otros Pod del clúster, esto se consigue desplegando una Pod Network.

A través de esta red se comunican todos los pods. Sin embargo, los pods no siempre tienen la misma IP: por ello, hay que utilizar los Services. Un Service también obtiene una IP asociada a él, al igual que cada Pod. El Servicio redirige el tráfico hace el Pod correspondiente.

Sin embargo, el Service no se une a la Pod Network, porque realmente el service no es nada, es un componente virtual que solo vive en la memoria del clúster de kubernetes.

El Service también tiene que ser accesible por cualquier Pod dentro del clúster: aquí entra el kube-proxy.

El Pod kube-proxy se ejecuta en cada Nodo del clúster de kubernetes, y su trabajo es monitorizar constantemente los Services del clúster, y cuando se crea uno nuevo, crear las reglas necesarias en su nodo para que se pueda enviar tráfico desde los pods de su nodo a los pods a los que redirige el Service creado.

Una forma de hacer esto es con las reglas iptables (iptables rules). En este caso, crea una regla iptables en cada nodo del clúster para reenviar el tráfico a la ip del Service creado.

Más adelante se verá todo esto con detalle en la sección de Networking.

Si se instala el clúster manualmente, descargar el binario de kube-proxy desde la página oficial de kubernetes y levantarlo como un servicio.

Si se instala el clúster con kubeadm, se despliega un pod kube-proxy en cada nodo del clúster. De hecho, se despliega como un DaemonSet.

### Pods

### ReplicaSets

En el `.spec` se pone `.template` y luego tal cual todo lo del pod (`.metadata`, `.spec`)

Si escalas un ReplicaSet a 6 réplicas, y lo has creado con un yaml en el que pone 3 réplicas, se escalará ok pero en el yaml seguirá poniendo 3.

`kubectl scale --replicas=6 -f replicaset.yaml`

`kubectl scale --replicas=6 replicaset my-replicaset`

Para actualizar un replicaset creado por un archivo, editar el archivo y luego ejecutar `kubectl replace replicaset my-replicaset`

Si se elimina un replicaset, todos los pods que gestiona también se eliminan.

Si no estoy seguro de qué apiVersion utiliza un recurso, ejecutar el comando `kubectl explain replicaset`

### Deployments

Para generar YAML, utilizar `--dry-run=client -o yaml > file.yaml`

Ejemplo: `kubectl create deployment my-deployment --replicas=3 --image=nginx:latest --dry-run=client -o yaml > deployment.yaml; k create -f deployment.yaml`

### Services

Ejemplo IP de un Nodo: `192.168.1.2`

Ejemplo IP de un Pod: `10.244.0.2`

Desde un nodo del clúster se resuelven las IP de todos los pods que estén en ese nodo.

Hay tres tipos diferentes de Services:

- **NodePort**. El Service escucha en un puerto del Nodo, y redirige el tráfico que entre por ahí a un puerto del Pod correspondiente.
- **ClusterIP**. El Service crea una IP virtual dentro del clúster para permitir comunicación entre diferentes Services.
- **LoadBalancer**. Se aprovisiona de un balanceador de carga para nuestra aplicación en los cloud providers correspondientes. Esto es más para cloud.

Comando útil: `kubectl expose pod redis --port=6379 --name redis-service --dry-run=client -o yaml`, automáticamente usa las labels del pod como selectors.

El comando `kubectl create service clusterip redis --tcp=6379:6379 --dry-run=client -o yaml` no utiliza las labels del pod como selectors, asume que los selectors son app=redis.

#### NodePort

- **TargetPort**: puerto en el Pod al que apunta el Service.
- **Port**: El puerto en el propio Service.
- **NodePort**: El puerto en el nodo. Rango: 30000 - 32767

El Service es como un servidor virtual dentro del nodo. Dentro del clúster, el Service tiene su propia dirección IP, y esa dirección se denomina la dirección **ClusterIP** del Service.

En el spec de un Service, está `type`y `ports` que es una lista, cada elemento de la lista tiene los tres elementos descritos arriba: `targetPort`, `port` y `nodePort`. El único obligatorio es `port`.

Para especificar a qué pods apunta el Service con ese `targetPort`, se utilizan labels & selectors. En el spec del Service se pone también el `selector.` y se ponen las labels del Pod.

El algoritmo que se utiliza para distribuir la carga en un Service NodePort es un algoritmo aleatorio, es decir, se distribuye la carga aleatoriamente.

Si hay tres pods, cada uno en un nodo diferente, el Service abre el mismo puerto en cada uno de los nodos (nodePort). De esta forma, accediendo a cualquiera de los tres nodos ...ip-nodo:30008, se accederá a la app.

Cuando los pods se van actualizando (ejemplo: cambian labels, etc.) el Service se actualiza automáticamente (hacer pruebas con esto).

El puerto se reserva en todos los nodos.

#### ClusterIP

Cada servicio recibe una IP y un nombre asignados dentro del clúster, y ese es el nombre que deben usar otros Pods para acceder al Service.

El yaml es igual pero quitándole la key `nodePort`

#### LoadBalancer

Kubernetes tiene soporte para integrarse con los balanceadores de carga nativos de varios proveedores cloud, y configura esto por nosotros.

En el yaml, se pone el `type: LoadBalancer`, y el resto igual que un NodePort.

Si se pone LoadBalancer en un entorno incompatible (VirtualBox), no tendrá ningún efecto, kubernetes no hará ninguna configuración adicional y será igual que tener un NodePort.

### Namespaces

Agrupación lógica de recursos de kubernetes.

En el namespace `kube-public` en teoría están los recursos que deberían ser accesibles por todos los usuarios.

En cuanto al DNS, un Pod resuelve un Service que está en su mismo Namespace simplemente con su nombre; si el Service está en otro namespace, tiene que poner `nombre-service.nombre-namespace.svc.cluster.local`.

Este patrón: nombre-servicio.namespace.service.dominio, siendo el dominio el del clúster.

Para cambiar el namespace activo por defecto: `kubectl config set-context $(kubectl config current-context) -n namespace`

Para limitar recursos en un namespace, utilizar `ResourceQuota`

Si al crear un recurso con `kubectl create -f nginx.yaml` ya existe, se produce un error.

Si al reemplazar un recurso con `kubectl replace -f nginx.yaml` no existe, se produce un error.

El comando `kubectl apply -f file.yaml` es listo y no falla nunca, además si en el -f pones un directorio, aplica todos los archivos yaml de ese directorio.

### Comandos útiles

Ejecutar `kubectl api-resources` para observar todos los recursos disponibles para utilizar. Sirve para ver los shortnames, apiVersion, etc. Muy útil!! Ojo a la diferencia entre recursos namespaced y recursos cluster-scoped.

Ejecutar `kubectl explain pods` para observar todos los campos de los Pods con su correspondiente explicación. Añadir un campo para ver sus detalles (`kubectl explain pods.spec`). Añadir `--recursive` para ver la lista completa de campos disponibles.

El comando `kubectl apply ...` tiene en cuenta el *Last Applied Configuration* del recurso correspondiente.

En kubernetes hay una *Live Object Configuration* de cada objeto (campo status, etc.)

Cuando se aplica un recurso con apply, se guarda la *Last Applied Configuration*, un JSON del objeto de kubernetes.

Los comandos create y replace no guardan la *Last Applied Configuration*.

La LAC se guarda en una anotación del recurso de kubernetes: `pod.annotations[0].kubectl.kubernetes.io/last-applied-configuration: {JSON...}`

---

## Sección 3 - Scheduling

### Manual Scheduling

Cuando no se tiene un scheduler en el clúster, o se quiere programar los pods por mi mismo, se hace manualmente.

Para ello, poner `.spec.nodeName` en un Pod (por defecto esto viene vacío). Esto solo se puede hacer a la hora de crear el Pod, pero si este ya está creado, Kubernetes no deja modificar el nodeName de un Pod. Por tanto, otra forma de asignar un Pod existente a un nodo es mediante un objeto `Binding`, con el target kind Node y target name nombre del nodo y luego le haces un curl a la API

Un Pod creado sin esta key, estará indefinidamente en estado Pending.

No se puede mover un Pod que ya está en un nodo a otro nodo en caliente. Si se ha creado el Pod desde un archivo yaml, y se quiere cambiar el nodeName, hay que utilizar el force en el comando `kubectl replace --force -f pod.yaml`

### Labels and Selectors

Las **labels** son etiquetas que se añaden a los objetos kubernetes en el apartado `.metadata.labels`.

Los **selectors** filtran por el valor de labels: `kubectl get pods --selector app=db,env=prod`

Un Pod puede tener más labels que su Deployment.

Las **anotaciones** guardan otros detalles, con fines informativos. Nombre, versión, datos de contacto, etc.

### Taints and Tolerations

Las *Taints* se ponen a los nodos con el objetivo de que los Pods no puedan ser programados en ellos.

Para poner Taint a un nodo: `kubectl taint nodes node-name key=value:taint-effect`.

El **taint-effect** determina lo que le pasará al Pod en caso de que no tolere la taint del nodo. Hay 3 diferentes:

- `NoSchedule`. El Pod no se programa en el nodo.
- `PreferNoSchedule`. Se intentará que el Pod no se programe en el nodo, pero no se garantiza.
- `NoExecute`. El Pod no se programa en el nodo, y todos los Pods existentes en el nodo que no toleren la taint son evictados.

`kubectl taint nodes master01 role=master:NoExecute`

Para ver las taints de un nodo: `kubectl describe node node01 | grep -i taints`

Para quitar una taint de un nodo: `kubectl taint node node01 key=value:NoSchedule-`

Las *Tolerations* se ponen en los Pods para que puedan ser programados en nodos que tienen *Taints*.

Ejemplo de Toleration: suponiendo que existe la siguiente Taint: `kubectl taint nodes node1 app = blue : NoSchedule`, la Toleration que habría que poner en un Pod para que se pudiera programar en este nodo sería la siguiente:

```yaml
spec:
  tolerations:
    - key: "app"
      operator: "Equal"
      value: "blue"
      effect: "NoSchedule"
# todos los valores deben ir entre comillas dobles ""
```

**Importante**: Las Taints y Tolerations son solo para repeler. No le dicen a un Pod que vaya si o si a un nodo concreto. Lo que le dicen al Nodo es que solo acepte Pods con Tolerations que toleren sus Taints.

**Importante**: La sintaxis de la Taint puede tener key=value (`env=prod:NoSchedule`) o solo key (`env:NoSchedule`). Para tolerar una Taint sin valor, entra en juego el operador especificado en la toleration.

Ejemplo: si el control plane tiene `node-role.kubernetes.io/control-plane:NoSchedule`, un Pod podría tolerarla así:

```yaml
tolerations:
  - key: "node-role.kubernetes.io/control-plane"
    operator: "Exists"
    effect: "NoSchedule"
```

El operador *Exists* significa: No me importa el valor; si existe una taint con esta clave, la tolero.

### Node Selectors

En el `.spec.nodeSelector` de un Pod se ponen `key: value`, que son labels definidas en un Nodo, con el objetivo de que ese Pod sea programado en un nodo que tenga esa label.

Para poner una label a un nodo: `kubectl label node node01 size=large`.

Para poner `nodeSelector` en un Pod:

```yaml
spec:
  nodeSelector:
    size: large
```

Los Node Selectors tienen limitaciones en cuanto a la lógica que se puede aplicar a la hora de elegir nodos. Ejemplos: Programa el Pod en un nodo Large OR Medium. Programa el Pod en un nodo NOT Small. Aquí entra en juego **Node Affinity**.

### Node Affinity

Es una versión evolucionada de Node Selector, que permite aplicar lógica más compleja a la hora de programar Pods.

Ejemplos en un Pod: (obtener detalles con `kubectl explain pod.spec.nodeAffinity...`), se puede pasar el flag `--recursive`.

```yaml
spec:
  affinity:
    nodeAffinity: # podAffinity | podAntiAffinity
      requiredDuringSchedulingIgnoredDuringExecution: # preferredDuringSchedulingIgnoredDuringExecution
        nodeSelectorTerms:
          - matchExpressions: # matchFields
            - key: size
              operator: In # NotIn | Exists | DoesNotExists | Gt | Lt
              values:
              - large
              - medium
```

Hay dos tipos de Node Affinity:

- `requiredDuringSchedulingIgnoredDuringExecution`: Si no se encuentra un nodo con esa label, el Pod se queda Pending sin programarse.
- `preferredDuringSchedulingIgnoredDuringExecution`: Si no se encuentra un nodo con esa label, el Pod se programa en cualquier otro nodo.

En ambos tipos está el `IgnoredDuringExecution`, por tanto si una label se elimina de un nodo que ya tiene pods con node affinity, no les pasa nada porque ya han sido programados.

**Ejercicio mental** para entender Taints, Tolerations y Node Affinity: Se tienen 5 nodos, 3 de colores y 2 sin color; se tienen 5 pods, 3 de colores y 2 sin color. Objetivo: que cada pod acabe en el nodo de su color.

### Resource Requirements

El `kube-scheduler` comprueba los recursos que requiere el Pod (`resources.requests.`) y los recursos disponibles en los nodos en los que el Pod puede ser programado.

Si no hay recursos en ningún nodo en el que se puede programar el Pod, se quedará Pending mostrando error en los eventos.

1 CPU (1000m) es igual a:

- 1 AWS vCPU
- 1 GCP Core
- 1 Azure Core
- 1 Hyperthread (en otros sistemas)

1Gi de memoria =! 1G de memoria

¿Qué pasa cuando se superan los limits establecidos?

- CPU: Throttle. El contenedor no puede usar más CPU que la que tiene su limit.
- Memory: OOM.  El contenedor puede usar más memoria que la que tiene su limit, pero si lo hace continuamente, muere (OOM).

Por defecto, kubernetes no asigna resources.requests ni resources.limits, por tanto cada Pod desplegado sin estos parámetros puede utilizar todo lo que quiera.

Comportamiento CPU:

- No Requests, No Limits: el Pod puede usar toda la CPU que quiera sin límite.
- No Requests, Si Limits: kubernetes pone los requests al mismo valor que los limits, lo cual no es ideal.
- Si Requests, Si Limits: se reserva para el Pod la CPU indicada en requests, y puede crecer hasta limits.
- Si Requests, No Limits: **Escenario ideal** según mumshad mannambeth. No estoy de acuerdo. Se reserva la CPU indicada, y se le deja utilizar toda la que necesite.

Comportamiento Memory:

- No Requests, No Limits: el Pod puede usar toda la memoria que quiera sin límite.
- No Requests, Si Limits: kubernetes pone los requests al mismo valor que los limits, lo cual no es ideal.
- Si Requests, Si Limits: se reserva para el Pod la memory indicada, no puede sobrepasar el limit.
- Si Requests, No Limits: se reserva para el Pod la memoria indicada, y puede utilizar lo que quiera.

**A diferencia de la CPU, no se puede hacer Throttling de Memory**.

**LimitRange**. Se define uno por namespace, y ponen valores por defecto en el uso de resources en los Pods que se crean sin estos valores. Si se modifica un LimitRange, no se modificará el valor de los resources de los Pods que ya han sido creados. Ejemplos de LimitRanges:

```yaml
# limit-range-cpu.yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: cpu-resource-constraint
spec:
  limits:
  - default: # limit
      cpu: 500m
    defaultRequest: # request
      cpu: 500m
    max: # limit
      cpu: "1"
    min: # request
      cpu: 100m
    type: Container

# limit-range-memory.yaml
apiVersion: v1
kind: LimitRange
metadata:
  name: memory-resource-constraint
spec:
  limits:
  - default:
      memory: 1Gi
    defaultRequest:
      memory: 1Gi
    max:
      memory: 1Gi
    min:
      memory: 500Mi
    type: Container
```

**ResourceQuotas**. Controlan los recursos que pueden consumir los namespaces. Se define uno por namespace. Ejemplo:

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: ns-quota
spec:
  hard:
    requests.cpu: "1"
    requests.memory: "1Gi"
    limits.cpu: "2"
    limits.memory: "2Gi"
    requests.nvidia.com/gpu: 4
```

También se puede controlar el número de recursos que hay creados en cada namespace:

```yaml
apiVersion: v1
kind: ResourceQuota
metadata:
  name: object-counts
spec:
  hard:
    configmaps: "10"
    persistentvolumeclaims: "4"
    pods: "4"
    replicationcontrollers: "20"
    secrets: "10"
    services: "10"
    services.loadbalancers: "2"
```

### DaemonSets

Levantan un Pod en cada nodo del clúster. Casos de uso:

- Monitorización
- kube-proxy (necesario en cada nodo del clúster)
- Networking (calico necesita un agente en cada nodo)
- etc.

El YAML del DaemonSet es igual que el de ReplicaSet, pero cambiando el kind.

### Static Pods

Se puede configurar al Kubelet para que despliegue pods desde un directorio de su nodo, en el que se encuentran los manifiestos YAML de dichos pods.

El Kubelet desplegará todo lo que esté en ese directorio. Si se hace algún cambio a alguno de estos manifiestos, el kubelet lo redesplegará.

Si se elimina un manifiesto de este directorio, el pod asociado automáticamente muere.

El Kubelet solo entiende de Pods, por tanto **solo** Se pueden desplegar **Pods** de esta forma, ningún notro recurso.

Esta carpeta del nodo en la que se encuentran los manifiestos de estos Static Pods puede encontrarse en cualquier diretorio del nodo, y se configura como un argumento a la hora de ejecutar el kubelet, la opción es: `--pod-manifest-path=/etc/kubernetes/manifests`. Hay otra forma de configurar esto: pasando al kubelet el flag `--config=kubeconfig.yaml` y en este archivo poniendo `staticPodPath: /etc/kubernetes/manifests`. **Esta segunda opción es la que se utiliza en clústeres desplegados con kubeadm**.

El kubelet puede crear Pods de varias formas:

- `Static Pods`: YAML de Pods en el directorio staticPodPath.
- `API Server`: A través de llamadas HTTP/HTTPS, el api server le dice al kubelet que cree pods.

**Importante**: El API Server es consciente de los static pods que despliega el kubelet. Esto es porque cuando el kubelet crea un static pod, también crea un pod "espejo" en el apiserver: se pueden hacer operaciones readonly sobre este pod, pero no se puede ni editar ni eliminar porque es un espejo. Solo se pueden eliminar o editar desde el manifest folder del nodo.

Al nombre del Static Pod se le añade automáticamente como sufijo el nombre del nodo.

**Casos de uso**. Como los static pods no dependen de los componentes del control plane para ser desplegados, los pods del propio control plane son static pods. Esta es la forma en la que kubeadm inicializa los clústeres de kubernetes: mete en el directorio de static pods de cada nodo maestro los yaml de los componentes del control plane (controller-manager, apiserver, etcd).

**Tip**. Para diferenciar un static pod de un pod normal, en el k get pods -A, los que lleven como sufijo el nombre de nodos, son static pods. Para asegurarse, mirar que el ownerReference de ese pod sea un nodo.

### Priority Classes

Establecen prioridad para ejecutar determinadas cargas de trabajo. Si el scheduler tiene que programar un Pod con una prioridad alta y no tiene recursos disponibles, liberará recursos eliminado otro Pod con prioridad más baja.

No son namespaced objects, es decir, no tienen que estar dentro de un namespace para poder ser utilizadas, sino que una vez se crean están disponibles para ser configuradas en cualquier Pod de cualquier namespace.

Hay dos rangos de Priority Classes:

- apps normales: van de -2M a 1M, siendo la prioridad más alta la del millón.
- apps del sistema: van de 1M a 2M.

Operaciones sobre priority classes:

- Listar: `kubectl get priorityclass`

Manifiesto YAML:

```yaml
apiVersion: scheduling.k8s.io/v1
kind: PriorityClass
metadata:
  name: high-priority
value: 1000000
description: "Priority class for mission critical Pods"
preemptionPolicy: PreemptLowerPriority # valor por defecto
```

Y en el Pod: `.spec.priorityClassName: high-priority`

Si no se especifica ninguna priorityClass en un Pod, por defecto se pone 0, pero se puede configurar este valor (no puede haber más de una priority class en default).

preemptionPolicy:

- `PreemptLowerPriority`: se matan los Pods menos prioritarios para que este se pueda programar.
- `never`. la prioridad se aplicaría a la hora de ser programados los pods, pero en caso de necesitar recursos, no pasa nada (no se los quita a pods con menor prioridad).

### Multiple Schedulers

Es posible utilizar mis propios schedulers en caso de querer aplicar un algoritmo propio a la hora de programar cargas de trabajo en mi cluster de kubernetes. Por tanto, pueden coexistir varios schedulers: el por defecto, y se pueden crear nuevos.

Observar configuración actual en el objeto `KubeSchedulerConfiguration`.

Para desplegar un nuevo scheduler, utilizar el binario correspondiente (el mismo u otro nuevo que haya creado). Si el clúster se ha desplegado con kubeadm, en el nuevo yaml del scheduler, poner la ruta kubeconfig al nuevo scheduler.conf y la config al yaml del scheduler.

Es importante el `leaderElection` de `KubeSchedulerConfiguration`: se utiliza cuando hay varias copias del scheduler ejecutándose en varios nodos maestros (HA).

Mirar en la documentación cómo configurar varios schedulers.

Listar schedulers: `kubectl get pods -n kube-system`.

Para utilizar un custom scheduler, en el yaml de un Pod: `.spec.schedulerName: my-custom-scheduler`.

Para saber qué scheduler programó el Pod, mirar los eventos del Pod, o los logs del Pod del scheduler.

### Scheduler Profiles

Proceso de Scheduling:

- **Scheduling Queue**. Los pods pendientes de planificación se almacenan en la cola de scheduling, donde se ordenan según su prioridad, definida mediante las PriorityClasses. Plugins que participan en este trabajo: `PrioritySort`.
- **Filtering**. El scheduler evalúa los nodos disponibles y descarta aquellos que no cumplen los requisitos del pod, ya sea por falta de CPU o memoria, restricciones de afinidad o antiafinidad, taints, o cualquier otra condición de programación. Plugins: `NodeResourcesFit`, `NodeName`, `NodeUnschedulable`.
- **Scoring**. A cada nodo candidato se le asigna una puntuación en función de distintos criterios de optimización, como el balanceo de carga o el aprovechamiento de recursos. Plugins: `NodeResourcesFit`, `ImageLocality`.
- **Binding**. Finalmente, el pod se vincula al nodo que ha obtenido la puntuación más alta, completando así el proceso de planificación. Plugins: `DefaultBinder`.

Extension Points:

Se pueden tener varios scheduler profiles a la vez, en el archivo `KubeSchedulerConfiguration`. Es tener varios schedulers pero corriendo todos en el mismo binario. Para configurar que cada uno se comporte de forma diferente, modificar este archivo. Ejemplo de archivo:

```yaml
apiVersion: kubescheduler.config.k8s.io/v1
kind: KubeSchedulerConfiguration
profiles:
- schedulerName: my-scheduler-2
  plugins:
    score:
      disabled:
        - name: TaintToleration
      enabled:
        - name: MyCustomPluginA
        - name: MyCustomPluginB
- schedulerName: my-scheduler-3
  plugins:
    preScore:
      disabled:
        - name: '*'
    score:
      disabled:
        - name: '*'
- schedulerName: my-scheduler-4
```

### Admission Controllers

El flujo normal a la hora de comunicarse con un clúster de kubernetes: kubelet -> Authentication -> Authorization -> Crear pod. Los Admission Controllers están después de Authorization y antes de crear el pod. Aplican medidas de seguridad que no se pueden aplicar con Authentication ni Authorization. Validan configuración, modifican requests, o hacen operaciones adicionales antes de que el Pod sea creado.

Por defecto ya vienen algunos Admission Controllers con kubernetes:

- AlwaysPullImages. Se asegurar de que siempre que se cree un Pod, la imagen que usa siempre se le haga pull.
- DefaultStorageClass.
- EventRateLimit.
- NamespaceExists.
- etc.

Ejemplo. Si quiero crear un pod en un namespace que no existe, mi request primero se autentica, luego se comprueba que tengo los permisos para hacerlo, y luego se pasaría el admission controller NamespaceExists, que sería el que se quejaría de que no existe el namespace y por tanto daría error antes de crear el pod.

Para ver los admission controllers habilitados: `kubectl exec kube-apiserver-controlplane -n kube-system -- kube-apiserver -h | grep enable-admission-plugins`.

Para habilitar nuevos admission plugins, editar el manifiesto /etc/kubernetes/manifests/kube-apiserver.yaml, y poner el flag `--enable-admission-plugins=NodeRestriction,NamespaceAutoProvision`.

También se pueden deshabilitar: `--disable-admission-plugins=DefaultStorageClass`.

#### Validating and Mutating Admission Controllers

Dos tipos de Admission Controllers. Hay algunos plugins que son de los dos tipos.

- **Validating Admission Controllers**. Validan recursos antes de crearlos. Ejemplo: NamespaceExists. Comprueba si el namespace existe antes de crear el recurso.
- **Mutating Admission Controllers**. Pueden modificar un recurso antes de crearlo. Ejemplo: DefaultStorageClass. Añade la default storageClass a los PVCs que se crean sin especificar este valor.

Los mutating son invocados antes que los validating.

Se puede tener nuestro propio servidor de admission controllers con mi propia lógica. Para ello, hay que configurar los MutatingAdmissionWebhook y los ValidatingAdmissionWebhook para que apunten al servidor Admission Webhook Server personalizado, que puede estar dentro o fuera del clúster.

La request viaja por el flujo authentication -> authorization -> admission controllers, cuando llega a esta última dispara el webhook mutating admission webhook o validating admission webhook según corresponda, y al server correspondiente se le pasa un objeto JSON `AdmissionReview` con información de la request. Entonces el servidor responde con otro objeto `AdmissionReview` indicando si la request está permitida o si no.

Para configurar todo esto:

1. Desplegar el Admission Webhook Server. Este servidor tiene que tener implementada la lógica de aceptar o rechazar requests, y de aceptar y responder requests con el formato que el webhook espera. En caso de desplegarlo dentro del clúster, hacerlo a través de un Deployment + un Service para hacerlo accesible.
2. Configurar el Admission Webhook Server.

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingWebhookConfiguration
metadata:
  name: "pod-policy.example.com"
webhooks:
- name: "pod-policy.example.com"
  clientConfig:
    url: "https://external-server.example.com" # única key que hay que poner en caso de tener servidor externo
    service:
      namespace: "webhook-namespace"
      name: "webhook-service"
    caBundle: "..."
  rules: # especifica cuándo se llama al admission webhook server
  - apiGroups: [""]
    apiVersions: ["v1"]
    operations: ["CREATE"]
    resources: ["pods"]
    scope: "Namespaced"
```

Por resumir:

1. Flujo de una request: kubectl -> authentication -> authorization -> admission controllers -> acción.
2. Admission Controllers. Admission Webhook Server por un lado y Admission Controllers por otro (NamespaceLifecycle, LimitRanger, ResourceQuota, DefaultStorageClass, MutatingAdmissionWebhook, ValidatingAdmissionWebhook). Los webhooks permiten lógica externa.

---

## Sección 4 - Logging & Monitoring

### Monitor Cluster Components

Kubernetes no viene con una solución de monitorización, pero hay muchas herramientas open source que sirven para esto:

- Metrics Server
- Prometheus
- Elastic Stack

Se puede tener un Metrics Server por clúster. Guarda la información obtenida de los nodos en memoria, no en disco; por tanto, no se puede ver información histórica. Para esto habría que utilizar otra herramienta.

El kubelet tiene un componente que se llama `cAdvisor` que es responsable de recuperar las métricas de rendimiento de los pods y exponerlas a través de la API del kubelet para que el apiserver las pueda ver.

Para instalar metrics-server: `kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml`

Comandos que utilizan la información del metrics server: `kubectl top nodes`, `kubectl top pods`

### Managing Application Logs

Nada importante en el curso de Mumshad.

---

## Sección 5 - Application Lifecycle Management

### Rolling Updates and Rollbacks

Cuando se crea un Deployment, se crea un nuevo rollout. Este rollout crea el ReplicaSet, que se almacena como una **revision** del deployment (Revision 1).

Cuando se modifique el Deployment en el futuro, se crea un nuevo rollout que crea una nueva revisión (2).

Esto funciona así para tener acceso al histórico de versiones de un Deployment y poder hacer rollback a cualquier versión.

Para ver el estado de un rollout: `kubectl rollout status deployment/mi-deployment`

Para ver el histórico de un deployment: `kubectl rollout history deployment/mi-deployment`

Para analizar una revisión concreta (hace un describe de esa versión): `kubectl rollout history deployment/my-deploy --revision n`

Hay dos estrategias de despliegue:

- **Recreate**. Elimina todas las réplicas existentes y levanta las nuevas con la nueva versión. Mala estrategia ya que hay pérdida de servicio.
- **Rolling Update**. Elimina réplicas antiguas una a una, y las va actualizando. Es la estrategia de despliegue por defecto. Dos parámetros: **maxUnavailable**, que indica cuántos pods pueden estar no disponibles durante la actualización; **maxSurge**, que indica cuantos pods adicionales puede crear kubernetes temporalmente durante la actualización, es decir, la suma total de los pods viejos y los pods nuevos. Combinación recomendada: maxUnavailable 0 (para no perder servicio), maxSurge 1 (permitir un pod extra).

También se puede actualizar la imagen de un Deployment con `kubectl set image deployment/my-deployment nginx=nginx:1.9.1`

Se puede ver en los eventos de un deployment, ante un nuevo rollout, la estrategia que se está utilizando: si se escala el replicaset a 0 y luego escala el nuevo a las réplicas que se tenían, es Recreate; si va escalando el replicaset viejo a 0 uno a uno y escalando el nuevo uno a uno, es Rolling Update.

Cuando se actualiza el Deployment, este crea una nueva ReplicaSet.

Para hacer un rollback: `kubectl rollout undo deployment/my-deployment`. Esto lo que hace es que el deployment utilice el replicaset antiguo.

Para ir a una revisión concreta: `kubectl rollout undo deployment/my-deploy --to-revision n`

### Configure Applications

En un Dockerfile, la diferencia entre entrypoint y cmd es que entrypoint se ejecuta siempre y es un comando, y cmd es una lista de un comando + parámetos para ese comando, y se le pueden pasar en el comando docker run. Se suelen combinar: en el entrypoint se pone el comando, y con el cmd se pasan parámetros para ese comando, que luego se pueden sobreescribir en el docker run.

En Kubernetes:

- `.spec.containers[].command: ["sleep"]`. Es como el entrypoint en un dockerfile. Lo sobreescribe.
- `.spec.containers[].args: ["10"]`. Es como el cmd en un dockerfile. Lo sobreescribe.

**Variables de entorno**. Tres tipos diferentes:

- `.spec.containers[].env[].name y .value: pink`. Se pasa el valor en texto plano.
- `.spec.containers[].env[].name y valueFrom.configMapKeyRef: cm`. Se pasa el valor a través de un configmap.
- `.spec.containers[].env[].name y valueFrom.secretKeyRef: secret`. Se pasa el valor a través de un secreto.

**ConfigMaps**. Claves key-valor que se inyectan en un Pod.

- `kubectl create configmap my-configmap --from-literal=key=value --from-literal=key2=value2`
- `kubectl create configmap my-configmap --from-file=app-config.properties`
- `kubectl create -f my-configmap.yaml`

```yaml
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config
data:
  APP_COLOR: blue
  APP_MODE: prod
```

Para inyectarlo en un Pod, se puede hacer de tres maneras diferentes:

- ENV: `.spec.containers[].envFrom[].configMapRef.name: app-config`
- Single ENV: `.spec.containers[].env[].valueFrom.configMapKeyRef.name y .key`
- Volume: `.spec.containers[].volumes[].name y .configMap.name: my-cm`

**Secrets**. Igual que los cm pero se guarda la info codificada.

- `kubectl create secret tipo my-secret --from-literal=key=value`
- `kubectl create -f my-secret.yaml`

```yaml
apiVersion: v1
kind: Secret
metadata:
  name: app-secret
data:
  DB_PASS: mypass # así no; hay que ponerla codificada en base64
```

El comando `kubectl extract` no existe en kubernetes vanilla: esto es de la `oc cli`.

Para inyectar un Secret en un pod, tres maneras diferentes:

- ENV: `.spec.containers[].envFrom[].secretRef.name: app-secret`
- Single ENV: `.spec.containers[].env[].valueFrom.secretKeyRef.name y .key`
- Volume: `.spec.containers[].env[].volumes[].name y .secret.name: app-secret`

**Nota**. Los valores de los Secrets se guardan en texto plano en el ETCD. Es posible configurar el clúster para que ciertos recursos se almacenen cifrados en el ETCD. Para ello hay que hacer lo siguiente (guiarse de la documentación oficial). Esto se llama **Cifrado en reposo**:

Ver: [Encrypting Confidential Data at Rest](https://kubernetes.io/docs/tasks/administer-cluster/encrypt-data/)

- Crear un archivo `EncryptionConfiguration`. En el apartado `providers`, el primer elemento es el que cifra: si está vacío, no hay cifrado. Colocar este archivo en el directorio `/etc/kubernetes/enc/enc.yaml`
- Añadir al YAML del API server el flag `--encryption-provider-config=/etc/kubernetes/enc/enc.yaml`
- Añadir al YAML del API server el volume y el volumeMount para montar este archivo en el pod del apiserver

Después de aplicar la configuración de encriptación en el clúster, para encriptar por ejemplo todos los secretos:

- `kubectl get secrets -A -o json | kubectl replace -f -`

### Multi Container Pods

Los contenedores de un mismo pod:

- Tienen el mismo ciclo de vida.
- Comparten red (se pueden referir entre ellos con localhost).
- Tienen acceso a los mismos volúmenes de almacenamiento.

Patrones de diseño:

- **Co-located Containers**. Co existen. No hay orden a la hora de arrancar los contenedores. `pod.spec.containers[]`
- **Init Containers**. Arrancan primero, hacen su trabajo y cuando lo terminan (con exit 0, es decir, con éxito) mueren y arranca el contenedor principal. Arranca el primero de la lista, cuando termina arranca el siguiente, y así hasta el main container. `pod.spec.initContainers[]`. Si un initContainer falla, el Pod entero se reinicia y todos los init containers se vuelven a levantar desde el principio.
- **Sidecar Containers**. Arrancan primero, hacen su trabajo y cuando lo terminan, siguen viviendo al lado del contenedor principal. Igual que los initContainers pero con restartPolicy: Always. `pod.spec.initContainers[].restartPolicy: Always`

Un **Ephemeral Container** es un contenedor temporal de depuración que se añade dinámicamente a un Pod en ejecución. Se usa principalmente con kubectl debug para inspeccionar aplicaciones sin reiniciarlas. Disponible como característica estable desde Kubernetes 1.25.

Opciones de restart de Pods (`restartPolicy`):

- **Always**. Por defecto. Reinicia el contenedor tras cualquier exit, independientemente del código del exit.
- **OnFailure**. Reinicia el contenedor solo tras un exit que no sea exit 0.
- **Never**. Nunca reinicia el contenedor.

### Self Healing Applications

**Nota**. Esta sección no entra en el CKA. Es del CKAD.

Kubernetes permite definir pruebas para monitorizar constantemente la salud de los contenedores de un Pod. Una prueba es un diagnóstico que se ejecuta periódicamente por el kubelet en un contenedor. Para ejecutar dicha prueba, el kubelet ejecuta código dentro del contenedor o hace una network request. A partir de los resultados de la prueba, kubernetes puede reiniciar contenedores insanos o parar de enviar tráfico a contenedores que no están ready.

**Tipos de pruebas**:

- **Startup probe**. Verifica si una aplicación dentro de un contenedor ha arrancado. Si está configurada, kubernetes no ejecuta liveness ni readiness probes hasta que la startup probe finaliza con éxito. Esta prueba solo se ejecuta en el arranque, a diferencia de la liveness y la readiness, que se ejecutan periódicamente. Si la startup probe falla, el kubelet mata el contenedor, y se activa su restartPolicy.
- **Liveness probe**. Determina cuándo reiniciar un contenedor, por posibles fallos que impidan el funcionamiento normal de la aplicación. Si falla un número de veces mayor al umbral establecido, el kubelet reinicia el contenedor. No esperan a que las readiness probes terminen con éxito: si se quiere esperar antes de ejecutar una liveness probe, se puede o bien configurar initialDelaySeconds o usar una startup probe. Han de ser utilizadas con cuidado.
- **Readiness probe**. Determinan cuando un contenedor está listo para recibir tráfico. Es útil para esperar a aplicaciones que ejecutan tareas iniciales que consumen tiempo, como establecer conexiones de red, cargar archivos, preparar cachés, etc. Si devuelven un estado Failed, el EndpointSlice controller elimina la IP del Pod de los EndpointSlices de todos los Servicios que matchean con el Pod. Al igual que la liveness probe, la readiness se ejecuta en el contenedor durante todo su ciclo de vida.

**Cuando usar cada prueba**:

- **Startup probe**. Pods que tienen contenedores que les lleva tiempo estar operativos. Si hay configurada una liveness pero el contenedor arranca en más tiempo que initialDelaySeconds + failureThreshold * periodSeconds, se debería cambiar a una startup probe que compruebe el mismo endpoint.
- **Liveness probe**. Realmente no es necesario ya que el kubelet aplicará la restartPolicy del pod cuando este muera. Un patrón de configuración de liveness es utilizar el mismo HTTP endpoint que la readiness, pero con un mayor failureThreshold. Esto asegura que el pod se vea en un estado not ready antes de que sea hard-killed.
- **Readiness probe**. Para empezar a mandar tráfico a un Pod solo cuando una prueba sea exitosa. Puede ser parecido a la liveness, pero la existencia de la readiness probe significa que el Pod arrancará sin recibir tráfico y solo empezará a hacerlo cuando esta prueba sea exitosa.

**Mecanismos de chequeo**. Diferentes maneras de comprobar el estado de un contenedor a través de una prueba. Cada prueba debe definir exactamente un único mecanismo de entre los siguientes:

- exec.
- grpc.
- httpGet.
- tcpSocket.

**Resultados de las pruebas**:

- Success.
- Failure.
- Unknown.

**Campos de configuración**. Luego cada tipo de prueba puede tener más campos de configuración.

- initialDelaySeconds.
- periodSeconds.
- timeoutSeconds.
- successThreshold.
- failureThreshold.
- terminationGracePeriodSeconds.

### Autoscaling

El autoescalado es la capacidad de actualizar la cantidad de recursos disponibles en función de la carga.

**Dos tipos de escalado**.

- Escalado de la infraestructura del clúster.
- Escalado de cargas de trabajo.

**Dos estrategias de escalado**:

- Escalado Horizontal. Clúster: añadir más nodos. Deployments: añadir más pods.
- Escalado Vertical. Clúster: aumentar recursos de un nodo. Deployments: aumentar recursos de un pod.

**Dos formas de realizar el escalado**:

- Manual. Clúster: añadir un nodo y ejecutar `kubeadm join ...`. Workloads: subir requests y limits de un deployment.
- Automática. Clúster: Cluster Autoscaler. Workloads: HPA y VPA.

**Cluster Autoscaler**.

**HorizontalPodAutoscaler**. Es la configuración para un escalado horizontal de un pod, que automáticamente gestiona las réplicas de cualquier recurso implementando el escalado del subrecurso basado en las métricas especificadas. Se necesita que esté instalado el metrics server, ya que el HPA lo ataca para escalar a partir de las métricas. Disponible a partir de kubernetes 1.23.

Crear hpa de forma manual: `kubectl autoscale deployment my-deploy --cpu-percent=50 --min=1 --max=10`

**In-Place Pod resizing**. Siempre que se modifican los resources de un contenedor, el pod se reinicia. Para evitar que se reinicie, activar la feature `InPlacePodVerticalScaling=true`. Clicar para ver más acerca de [feature gates](https://kubernetes.io/docs/reference/command-line-tools-reference/feature-gates/). Estas se pueden habilitar o desactivar por cada componente del clúster.

Una feature gate puede tener varios niveles de madurez:

- **Alpha**. Deshabilitada por defecto. Puede tener bugs. Utilizar solo en clústeres de test.
- **Beta**. Comúnmente habilitada por defecto. Ha sido correctamente testeada.
- **GA (General Availability) | Stable**. Siempre habilitada por defecto.
- **Deprecated**. Deprecada.

**Limitaciones de In-Place Pod Resizing**:

- Solo se pueden cambiar recursos de CPU y memoria.
- La QoS Class del Pod no puede cambiar.
- Los init containers y ephemeral containers no pueden ser escalados.
- Resource requests and limits no pueden ser eliminados una vez establecidos.
- El memory limit de un contenedor no puede ponerse inferior a su uso actual (se quedará InProgress hasta que baje el uso).
- Los pods en windows no pueden ser resized.

**VerticalPodAutoscaler**.

Al igual que el HPA, el VPA continuamente monitoriza las métricas, por tanto tiene que estar instalado el metrics-server.

A diferencia del HPA, el VPA no viene instalado en kubernetes, por tanto hay que [instalarlo manualmente](https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler).

Tiene tres módulos:

- Admission Controller. Reinicia el pod con los nuevos valores.
- Recommender. Obtiene información del metrics server y crea recomendaciones.
- Updater. Elimina el Pod en base a lo que dice el recommender.

El VPA puede funcionar en cuatro modos diferentes:

- Off. Solo recomienda, no modifica nada. Las recomendaciones se almacenan en el status del objeto vpa.
- Initial. Solo modifica en la creación de los pods, no después (solo aplica a los nuevos, no a los existentes).
- Recreate. Evicta pods si sus requests difieren considerablemente de las recomendaciones.
- Auto (deprecado). Es como recreate.
- InPlaceOrRecreate. Intenta actualizar los resource requests y limits del pod sin reiniciarlo siempre y cuando sea posible.
- InPlace. Usa in-place pod resize feature para aplicar cambios sin disruptar el pod (sin reiniciarlo o evictarlo). A diferencia de InPlaceOrRecreate, este modo nunca recurre al evictamiento: si falla, lo intenta más adelante. Nunca evicta.

---

## Sección 6 - Cluster Maintenance

### OS Upgrades

El tiempo que tarda un pod en volver a estar ok se conoce como pod eviction timeout, este valor se establece en el controller manager y por defecto es de 5 minutos (tolerationSeconds: 3600).

Comandos para mantenimiento de nodos:

- `kubectl cordon node01`. Acordona el nodo. Lo marca como Unschedulable para que no le entre más carga.
- `kubectl drain node01`. Acordona el nodo y evicta todos los pods que tiene, dejándolo sin carga. Ver flags disponibles.
- `kubectl uncordon node01`. Desacordona el nodo.

### Kubernetes Releases

En `kubectl get nodes` se puede ver la versión de kubernetes que tiene el clúster. Todos los componentes del control plane tienen la misma versión v1.XX.Y: kube-apiserver, controller-manager, kube-scheduler, kubelet, kube-proxy, kubectl.

Algunos componentes no tienen la misma versión, ya que son proyectos separados de kubernetes:

- ETCD cluster.
- CoreDNS.

### Cluster Upgrade

Los componentes del control plane pueden estar en versiones diferentes, pero:

- Ninguno puede estar en una versión superior a la del api-server.
- El controller manager y el kube scheduler pueden estar hasta una versión por debajo del api server.
- El kubelet y el kube-proxy pueden estar hasta tres versiones por debajo del api server.
- El kubectl puede estar hasta una versión por encima del apiserver y hasta una versión por debajo.

Kubernetes solo soporta las tres últimas versiones lanzadas, la cuarta pasa a Un-supported. Se recomienda actualizar versión minor a minor, una a una. Varias formas de actualizar kubernetes:

- En un clúster en un proveedor cloud, es muy sencillo, es automático.
- En un clúster con kubeadm: `kubeadm upgrade plan`, `kubeadm upgrade apply`, etc.
- En un clúster instalado manualmente, actualizar componente a componente manualmente.

Primero se actualizan los nodos maestros y luego los workers. En caso de haber un único nodo maestro, mientras este se actualiza el clúster sigue operativo prestando servicio pero no se puede utilizar la api ni hacer nada contra el clúster: los controller managers no funcionan, etc.

Los workers se actualizan uno a uno para que no haya pérdida de servicio. En cloud hay otra estrategia: incluir nuevos nodos en la nueva versión, mover la carga, y retirar los nodos en la versión antigua.

La herramienta kubeadm utiliza la misma versión que kubernetes, por tanto hay que actualizarla también antes del upgrade plan. Utilizar este comando para planificar la actualización del cluster de kubernetes. Kubeadm no actualiza el kubelet de cada nodo, esto hay que hacerlo manualmente. Con kubeadm entonces sería (en los master):

0. `kubectl drain node01`
1. `apt-get upgrade -y kubeadm=x.y.z`
2. `kubeadm upgrade plan`
3. `kubeadm upgrade apply v1.xx.y`
4. `kubectl get nodes` sigue mostrando la versión vieja ya que esto muestra la versión del kubelet instalado en cada clúster.

Actualizar el kubelet:

1. `apt-get upgrade -y kubelet=x.y.z`
2. `systemctl restart kubelet`. Ahora el `k get nodes` sí mostrará la nueva versión.

En los worker:

1. `kubectl drain node01`
2. `apt-get upgrade -y kubeadm=x.y.z`
3. `apt-get upgrade -y kubelet=x.y.z`
4. `kubeadm upgrade node config --kubelet-version v1.xx.y`
5. `systemctl restart kubelet`
6. `kubectl uncordon node01`

Ver enlace: [Actualizando kubeadm clusteres](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/).

Practicar actualización en un clúster de CKA de `killercoda`.

**RESUMEN de la actualización de un clúster con kubeadm:**

1. **Analizar y actualizar el repositorio de paquetes**.

    a. Ver listado de repositorios: `ls -l /etc/apt/sources.list.d`

    b. Inspeccionarlos: `cat /etc/apt/sources.list.d/kubernetes.list`

    c. Ver de qué repositorio viene un paquete: `sudo apt-cache policy kubeadm`

    d. Si el salto va a ser de minor (v1.36 a v1.37), hay que modificar el archivo `/etc/apt/sources.list.d/kubernetes.list`, y cambiar `https://pkgs.k8s.io/core:/stable:/v1.36/deb/` por `https://pkgs.k8s.io/core:/stable:/v1.37/deb/`.

2. **Determinar a qué versión de kubernetes se va a saltar**. Después de haber actualizado la configuración de las ramas del repositorio `kubernetes.list`, ejecutar `sudo apt update` y `sudo apt-cache madison kubeadm` para ver las versiones disponibles en el repositorio para descargar kubeadm, ya que primero hay que actualizar esta herramienta a la versión objetivo de kubernetes que se quiere instalar.

3. Actualizar nodos del control plane.

    a. Elegir un nodo del control plane primero. Debe tener el archivo `/etc/kubernetes/admin.conf`

    b. Drenarlo: `kubectl drain master01 --ignore-daemonsets`

    c. Actualizar kubeadm: `sudo apt-mark unhold kubeadm && sudo apt-get update && sudo apt-get install kubeadm='version de madison' -y && sudo apt-mark hold kubeadm`

    d. Comprobar version: `kubeadm version`

    e. Verificar el plan de actualización: `<sudo> kubeadm upgrade plan`. Este comando comprueba que el clúster puede ser actualizado, y descarga las versiones a las que se puede actualizar, además de mostrar una tabla con la versión de los estados de configuración de los componentes. Además, automáticamente renueva los certificados que gestiona en el nodo (se puede deshabilitar esto con `--certificate-renewal=false`).

    f. Actualizar: `<sudo> kubeadm upgrade apply v1.37.x`

    g. Actualizar manualmente el plugin del proveedor de CNI. Comprobar las instrucciones de cada proveedor en [addons](https://kubernetes.io/docs/concepts/cluster-administration/addons/).

    h. Para el resto de los nodos control plane: `<sudo> kubeadm upgrade node`. No es necesario volver a ejecutar `kubeadm upgrade plan` ni actualizar el CNI provider plugin.

    i. Actualizar kubelet y kubectl: `sudo apt-mark unhold kubelet kubectl && sudo apt-get update && sudo apt-get install -y kubelet='1.37.x-*' kubectl='1.37.x-*' && sudo apt-mark hold kubelet kubectl`

    j. Reiniciar el kubelet. `sudo systemctl daemon-reload && sudo systemctl restart kubelet`

4. Actualizar worker nodes.

    a. Hay que tener en cuenta la carga del clúster, para ir de n en n workers.

    b. El procedimiento cambia si son linux o windows.

NOTAS.

- Para el CKA, hay que tener en cuenta que kubeadm es una herramienta que se ejecuta en los nodos, no desde fuera del clúster. Habrá que hacer SSH al nodo correspondiente, y se ejecutarán los comandos desde ahí.

- Se actualizan tres componentes: kubeadm, componentes del control plane, y el kubelet.

### Backup and Restore Methods. ETCDCTL & ETCDUTL

Comandos de backup:

- `kubectl get all -A -o yaml > all-deploy-services.yaml`

Lo correcto a la hora de hacer un backup es hacer el backup del propio ETCD.

Para hacer un backup del etcd: `etcdctl snapshot save etcd.db`

Para ver el estado del backup: `etcdctl snapshot status etcd.db --write-out=table`

Para restaurar el clúster a este backup del ETCD:

1. Parar el api-server: `systemctl stop kube-apiserver`

2. Restaurar: `etcdctl snapshot restore etcd.db --data-dir /var/lib/etcd-from-backup`

3. Cambiar la configuración del ETCD para que el --data-dir apunte a este nuevo directorio.

4. Reiniciar servicio: `systemctl daemon-reload && systemctl restart etcd`

5. Arrancar el api-server: `systemctl start kube-apiserver`

NOTAS:

- Asegurarse de que `etcdctl` está en versión 3.x antes de ejecutar cualquier comando: `etcdctl version`.

- En cada comando `etcdctl` hay que poner los siguientes flags:

```bash
ETCDCTL_API=3 etcdctl \
  --endpoints=https://127.0.0.1:2379 \
  --cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key \
  snapshot save /backup/etcd-snapshot.db
```

- Diferencia entre etcdctl y etcdutl:

  - **etcdctl**. Cliente para interactuar con un clúster etcd en ejecución. Sirve para crear snapshots.
  - **etcdutl**. Utilidad offline para operaciones administrativas sobre snapshots y datos. Sirve para operar sobre snapshots: verificarlos, restaurarlos, inspeccionarlos.

---

## Sección 7 - Security

### Kubernetes Security Primitives

Cuando se piensa en seguridad en Kubernetes, hay que responder a dos preguntas, relativas al API Server:

- ¿Quién puede acceder?: Mecanismos de **Autenticación**
- ¿Qué pueden hacer?: Mecanismos de **Autorización**

Varias formas de Autenticación:

- Static Token file
- Certificates
- External Authentication Providers - LDAP
- Service Accounts

Varias formas de Autorización:

- RBAC Authorization (Role Based Access Control)
- ABAC Authorization (Attribute Based Access Control, obsoleto)
- Node Authorization
- Webhook Mode

Toda la comunicación entre los componentes del control plane del clúster se realiza de forma cifrada con **TLS Certificates**.

La comunicación entre las aplicaciones desplegadas en el clúster: por defecto cada pod puede acceder al resto de pods del clúster, en cualquier namespace, pero se puede restringir la comunicación entre ellos a través del uso de NetworkPolicies.

### Authentication

Se pueden tener varios tipos de usuarios accediendo al clúster:

- Administradores (usuario)
- Desarrolladores (usuario)
- Bots (service account)
- Agentes IA (service account)

En kubernetes no se puede crear usuarios tal cual, no se puede hacer kubectl create user user1, pero sí se pueden crear serviceaccounts.

Esta sección se centra en la autenticación de usuarios reales (y no service accounts).

Toda autenticación de usuarios se realiza contra el kube-apiserver, ya sea por acceso por kubectl o atacando directamente a la api de kubernetes.

Hay varios mecanismos de autenticación:

- Static Token File. Simple y antiguo. Fichero CSV local que el kube-apiserver carga al arrancar y que contiene una lista de tokens válidos. No se recomienda su uso en producción porque los tokens son estáticos, no expiran, no existe rotación automática, los cambios requieren reiniciar el API server.
- Certificates. Lo veremos más adelante.
- Identity Services. Lo veremos más adelante.

### TLS

Formación inicial de TLS. Competencias que hay que saber:

1. ¿Qué son los certificados TLS?
2. ¿Cómo se generan?
3. ¿Cómo se observan?
4. ¿Cómo usa kubernetes los certificados?
5. ¿Cómo se configuran?
6. ¿Cómo se hace troubleshooting de problemas relacionados con certificados?

**Qué son**. Claves que se utilizan para cifrar archivos en texto plano, para que la comunicación entre dos actores se realice de forma cifrada, y si un atacante roba la información, no pueda hacer nada con ella porque está cifrada.

- **Encriptación simétrica**. Misma clave para encriptar y decriptar los datos.
- **Encriptación asimétrica**. Diferente clave para encriptar y decriptar los datos. Private Key (privado) + Public Lock (público). El public solo puede ser decriptado con esa única private.

Para generar par de claves privada y pública (SSH): comando `ssh-keygen`. Genera id_rsa (clave privada) y id_rsa.pub (clave pública). En el servidor se pone la pública y el cliente usa la privada para acceder. Cada usuario puede generar su par de claves, y se coloca la pública en los servidores para que puedan acceder con su privada.

Para generar profesionalmente claves privada y pública, no tan adaptadas a ssh, ejecutar el comando `openssl genrsa -out kube.key 1024`

Por tanto un certificado contiene información de la clave pública, nombres DNS, y lo más importante, quién lo ha firmado.

Los certificados que son autofirmados se llaman **Self-Signed Certificates**: automáticamente no son seguros porque los has firmado tú. Para obtener un certificado firmado por una entidad en la que confíen los navegadores web, aparece el concepto de Certificate Authority (CA). Son organizaciones que pueden firmar legítimamente los certificados.

Hay que crear un **Certificate Signing Request (CSR)** para que lo firmen estas CAs, comando: `openssl req -new -key kube.key -out kube.csr -subj "/C=US/ST=CA/O=MyOrg, Inc./CN=kube.com"` y esto genera kube.key y kube.csr. Luego, la CA valida la información del certificado, y lo devuelve firmado.

Para asegurar que la CA es legítima, hay que cargar en el navegador la public key de dicha CA para que este confíe en todos los certificados firmados por esa CA.

El servidor, para comprobar que el cliente es legítimo, puede solicitar al cliente un par de claves válidas.

Toda esta infraestructura y la gestión de certificados se denomina como PKI: Public Key Infrastructure.

Convenciones:

- Certificados con Public Keys suelen ser .crt y .pem
- Certificados con Private Keys suelen ser .key y .key.pem

### TLS in Kubernetes

La comunicación del administrador con el api server ha de estar cifrada, así como la comunicación entre todos los componentes del clúster de kubernetes.

Servidores + Certificados de servidores, para autenticar a sus clientes:

- **API Server**: apiserver.crt | apiserver.key
- **ETCD Server**: etcd-x-server.crt | etcd-x-server.key
- **Kubelet Server**: kubelet.crt | kubelet.key

Clientes + Certificados de clientes, para autenticarse contra los servidores:

- **Administrador del clúster**: admin.crt | admin.key
- **Scheduler**: scheduler.crt | scheduler.key
- **Controller Manager**: controller-manager.crt | controller-manager.key
- **Kube Proxy**: kube-proxy.crt | kube-proxy.key
- **API Server -> ETCD**: apiserver-etcd-client.crt | apiserver-etcd-client.key. El API Server es el único componente que se comunica con el clúster ETCD. Como cliente del servidor etcd puede utilizar los mismos certificados que utiliza como servidor, pero se recomienda utilizar otros certificados nuevos.
- **API Server -> Kubelet**: apiserver-kubelet-client.crt | apiserver-kubelet-client.key. El API Server se comunica como cliente con el kubelet de cada nodo
- **Kubelet -> API Server**: kubelet-client.crt | kubelet-client.key.

Ver sección: [PKI certificates and requirements](https://kubernetes.io/docs/setup/best-practices/certificates/)

Kubernetes obliga a que haya al menos una CA en el clúster. Puede haber más de una: por ejemplo, una para todos los componentes del clúster, y otra específica para el ETCD. La CA utilizada tiene su propio par de claves: ca.crt | ca.key

Generación de los certificados. Para generar los certificados del clúster de kubernetes, hay varias herramientas que se pueden utilizar: EASYRSA, OPENSSL, CFSSL, etc. La más común es OPENSSL.

- **Generación de la CA**

```bash
# Generar ca.key
openssl genrsa -out ca.key 2048

# Generar CSR (Certificate Signing Request)
openssl req -new -key ca.key -subj "/CN=KUBERNETES-CA" -out ca.csr

# Firmar los certificados
openssl x509 -req -in ca.csr -signkey ca.key -out ca.crt
```

- **Claves del Usuario Administrador (kube-admin)**

```bash
# Generar admin.key
openssl genrsa -out admin.key 2048

# Generar CSR - Importante la unidad organizativa del usuario en el CSR: lo veremos más adelante
openssl req -new -in admin.key -subj "/CN=kube-admin/OU=system:masters" -out admin.csr

# Firmar clave, generando admin.crt
openssl x509 -req -in admin.csr -CA ca.crt -CAkey ca.key -out admin.crt
```

- **Generación del resto de certificados para clientes**: misma metodología. Utilizar system en la OU.

- **Generación de certificados para ETCD**. Mismo procedimiento. En caso de HA, hay que generar otro certificado para los nodos del clúster ETCD.

- **Generación de certificados para API Server**. Es el componente más famoso: todos los componentes del clúster hablan con él. El procedimiento varía ya que tiene varios DNS.

```cnf
# openssl.cnf
[req]
req_extensions = v3_req
distinguished_name = req_distinguished_name
[v3_req]
basicConstraints = CA:FALSE
keyUsage = nonRepudiation,
subjectAltName = @alt_names
[alt_names]
DNS.1 = kubernetes
DNS.2 = kubernetes.default
DNS.3 = kubernetes.default.svc
DNS.4 = kubernetes.default.svc.cluster.local
IP.1 = 10.96.0.1
IP.2 = 172.17.0.87
```

```bash
# Generar CSR
openssl req -new -key apiserver.key -subj "/CN=kube-apiserver" -out apiserver.csr -config openssl.cnf

# Firmar la key, generando el crt
openssl x509 -req -in apiserver.csr -CA ca.crt -CAkey ca.key -CAcreateserial -out apiserver.crt -extensions v3_req -extfile openssl.cnf -days 1000

# Colocar en las rutas especificadas en la configuración del kube-apiserver
```

- **Generación de certificados para Kubelet Server**. Generar un par de claves para cada nodo del clúster, usando el nombre del nodo como sufijo de las claves, y referenciando a estas claves en el KubeletConfiguration.

- **Generación de certificados para kubelet como cliente del api server**. Igual, generar un par de claves para cada nodo, y utilizar el system:node:node-name en la OU del CSR.

El concepto de certificado solo recoje la parte pública de las claves, es decir, solo tiene la clave pública e información relacionada con esta. El concepto certificado no hace referencia a la clave privada.

En caso de querer generar todos los certificados del clúster de kubernetes por mi mismo, en el siguiente enlace se puede ver todos los que hay que crear: [Certificate Paths](https://kubernetes.io/docs/setup/best-practices/certificates/#certificate-paths)

### View Certificates Details

Lo primero es saber cómo fue levantado el clúster: The Hard Way vs kubeadm vs proveedor cloud.

Por cada componente del clúster, lo ideal es sacar información de todos sus certificados:

- Componente (kube-apiserver | etcd | kubelet | kube-scheduler | kube-controller-manager | kube-proxy)
- Tipo (Servidor | Cliente -de quién-)
- Certificate Path
- CN Name
- ALT Names
- Organization
- Issuer
- Expiration

En un clúster levantado con kubeadm:

1. Observar rutas de certificados en la configuración del API Server en /etc/kubernetes/manifests/kube-apiserver.yaml

2. Ver detalles del certificado del apiserver: `openssl x509 -in /etc/kubernetes/pki/apiserver.crt -text -noout`

3. Mismo procedimiento para el resto de certificados.

4. Troubleshooting de certificados: comprobar que los certificados tienen los CN Name correctos, así como los ALT Names, que los certificados forman parte de la organización (OU) correcta (system:masters, system:node:..., etc.), que están firmados por el issuer correcto, y que no han expirado.

5. Si algún componente del control plane está caído, los comandos kubectl seguramente no funcionen. Por tanto para hacer troubleshooting, analizar logs desde algún nodo control plane con el comando `crictl logs contenedor01`

Ver sección [PKI certificates and requirements](https://kubernetes.io/docs/setup/best-practices/certificates/)

Ejercicios prácticos:

- Para identificar el certificado utilizado por el api server, observar los flags `--tls-cert-file` y `tls-private-key-file` del contenedor del kube-apiserver. OJO a si te piden identificar el certificado o la clave privada, que no es lo mismo

- ETCD tiene su propia CA, por tanto en el examen es posible que el api server esté caído por error de certificate signed by unknown authority porque se esté apuntando desde el apiserver a la CA de etcd errónea.

### Certificates API

Para que un nuevo administrador pueda loguearse en el clúster, este tiene que generar una clave privada y mandar un CSR para que yo como admin lo pueda firmar y generarle un certificado. Cada vez que se caduca la sesión hay que generar un nuevo CSR.

La herramienta kubeadm crea un par de claves ca.crt y ca.key y las guarda en el nodo maestro.

Hasta ahora hemos estado firmando CSRs manualmente, pero necesitamos una forma automática de gestionar certificados, firmar CSRs, rotar certificados cuando expiren, etc. Kubernetes viene con una Certificate API que hace todo esto.

Ahora, cuando el administrador recibe un CSR de otro nuevo usuario del clúster, en lugar de entrar al nodo maestro y firmarlo manualmente, crea un objeto kubernetes llamado `CertificateSigningRequest`. Estos objetos se pueden ver con comandos kubectl fácilmente, así como revisar y aprobar los CSRs correspondientes, y compartir los certificados con los usuarios.

Proceso de dar de alta un usuario en el clúster:

1. Usuario crea una key (clave privada): `openssl genrsa -out jane.key 2048`

2. Usuario genera un CSR con la nueva key: `openssl req -new -in jane.key -subj "/CN=jane" -out jane.csr`

3. Usuario envía el CSR al Administrador, que lo pasa a base64: `cat jane.csr | base64 | tr -d "\n"`

4. Administrador crea un `CertificateSigningRequest` a partir de este CSR.

5. Administrador aprueba el nuevo CSR: `kubectl certificate approve jane-csr`

6. Administrador extrae el nuevo certificado público generado, y se lo envía al Usuario: `kubectl get csr jane-csr -o json | jq -r .items[].status.certificate | base64 -d > jane.crt`

7. Administrador verifica el nuevo certificado: `openssl x509 -in jane.crt -text -noout`

8. Administrador crea un usuario kubeconfig para el usuario: `kubectl config set-credentials jane --client-key=jane.key --client-certificate=jane.crt --embed-certs=true`

Todas estas operaciones se realizan automáticamente por el Controller Manager: CSR-APPROVING y CSR-SIGNING. Para ver las claves que utiliza para realizarlo, analizar los siguientes flags del archivo /etc/kubernetes/manifests/kube-controller-manager.yaml: `--cluster-signing-cert-file` y `--cluster-signing-key-file`.

```yaml
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: jane-csr
spec:
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 600 # seconds
  usages:
    - client auth
  request: <BASE64_ENCODED_CSR>
```

Ver: [Certificates and Certificate Signing Requests](https://kubernetes.io/docs/reference/access-authn-authz/certificate-signing-requests/)

Ejecutar: `kubectl explain csr.spec`

Ejercicio típico del examen CKA: Crear un usuario Jane perteneciente al grupo developers

### KubeConfig

Para no utilizar los siguientes flags en todos los comandos kubectl, se crea el archivo $HOME/.kube/config:

- --server
- --client-key
- --client-certificate
- --certificate-authority

El formato de KubeConfig tiene tres secciones:

- Clusters: Listado de clústeres (development, preproduction, production, etc.)
- Contexts: Enganchan Users con Clusters. Definen que User Account se utilizará para acceder a qué cluster. Se puede poner un namespace, entonces al cambiar a ese contexto, siempre se estará en ese namespace.
- Users: Listado de usuarios (admin, dev user, prod user, etc.). Cada uno puede tener diferentes privilegios en cada uno de los clústeres.

Recuerda: en este archivo no se está creando ningún usuario ni definiendo nada nuevo de autenticación. Estamos utilizando usuarios que ya existen con privilegios que ya existen, e indicando a qué clúster vas a acceder con qué usuario.

La relación entre el KubeConfig y los flags del kubectl es la siguiente:

- Clusters: --server
- Users: --client-key, --client-certificate, --certificate-authority: va en la sección users
- Contexts: une flag de server con flags de user

```yaml
# $HOME/.kube/config
apiVersion: v1
kind: Config
clusters:
  - name: production
    cluster:
      certificate-authority: ca.crt
      # certificate-authority-data: BASE64_CA_CRT_ENCODED
      server: https://production:6443
contexts:
  - name: kube-admin@production
    context:
      cluster: production
      user: kube-admin
users:
  - name: kube-admin
    user:
      client-certificate: admin.crt
      # client-certificate-data: BASE64_CRT_ENCODED
      client-key: admin.key
      # client-key-data: BASE64_KEY_ENCODED
```

Hay comandos kubectl que permiten modificar los kubeconfigs:

- Ver la configuración actual: `kubectl config view -kubeconfig=my-custom-config`
- Cambiar al usuario de pro y al clúster de production: `kubectl config use-context admin-prod@production`
- Ver opciones disponibles: `kubectl config -h`

### API Groups

Hay varios grupos de APIs en la API principal de Kubernetes (production-k8s:6443/)

- /metrics
- /healthz
- /version
- /api
- /apis
- /logs

Nos centraremos en /api y en /apis.

- **/api**. **Core API Group**. Es donde todas las funcionalidades core existen: Pod, Service, Secret, ConfigMap, Namespace, Node, PersistentVolume, PersistentVolumeClaim. Es el grupo original de Kubernetes. No tiene nombre de grupo, por eso su endpoint es simplemente: /api/v1

- **/apis**. **Named API Groups**. Conforme Kubernetes creció, meter todos los recursos en /api/v1 se volvió inmanejable. Por eso se introdujeron los API Groups, cada uno con **resources** y una o varias versiones. Sobre cada uno de estos resources hay un listado de operaciones que se puede realizar: list, get, create, delete, update, watch. Estas operaciones se denominan **verbs**.

  - /apps. /v1/deployments, /v1/statefulsets, etc.

  - /extensions.

  - /networking.k8s.io. /v1/networkpolicies, etc.

  - /storage.k8s.io.

  - /authentication.k8s.io.

  - /certificates.k8s.io. /v1/certificatesigningrequest, etc.

Ver documentación: [API Groups](https://kubernetes.io/docs/reference/kubernetes-api/group-versions/)

### Authorization

Una vez que el usuario se ha autenticado correctamente, ahora entra en juego la Authoritzation, es decir, qué cosas puede hacer sobre qué recursos.

Diferentes formas / modos de Authorization:

- Node. El Node Authorizer es el que se encarga de gestionar la autorización de los kubelets al api server. El certificado que presenta el kubelet tiene el grupo system:node:node01. Es decir, cualquier usuario perteneciente al grupo system:node es autorizado por el Node Authorizer y tiene permisos para hacer todo lo que necesite hacer un Kubelet.

- ABAC. Attribute Based Access Control. Especificas en un archivo de configuración cargado en el API Server qué usuarios tienen qué permisos sobre qué recursos. Sin embargo, cada vez que hay que hacer un cambio, hay que modificar este archivo y reiniciar el API Server.

- RBAC. Role Based Access Control. Se definen roles, y luego se indica qué usuarios tienen qué roles. Los roles definen permisos sobre recursos.

- Webhook. Herramientas de terceros (como OPA) se pueden conectar a la API de kubernetes a través de webhooks para preguntar si un usuario debería tener acceso a la operación que quiere realizar.

- AlwaysAllow. Siempre permite todo.

- AlwaysDeny. Siempre deniega todo.

El modo de autorización se especifica en el api-server en el flag `--authorization-mode`, por defecto es AlwaysAllow, pero puede ser cualquiera de los mencionados en la lista. Si se tienen varios modos, cada solicitud se autoriza siguiendo el orden de los modos de autorización indicados: es decir, se deniega una, se pasa al siguiente modo.

En una instalación con kubeadm: `--authorization-mode=Node,RBAC`

### RBAC - Role Based Access Controlls

Ver documentación: [Using RBAC Authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

Lo primero es crear un recurso `Role`. Ejecutar `kubectl explain role`

Ver documentación: [Role](https://kubernetes.io/docs/reference/kubernetes-api/rbac/role-v1/)

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: developer-role
  namespace: dev # solo se aplicará el rol en el namespace seleccionado
rules:
- apiGroups: [""] # "" representa el core API group y "*" representa todos los API groups
  resources: ["pods"]
  verbs: ["list", "get", "create", "update", "delete"] # "*" representa todos los verbs
- apiGroups: [""]
  resources: ["configmap"]
  verbs: ["create"]
  resourceNames: ["blue", "orange"] # solo aplicaría a los configmaps que se llamen blue y orange
```

El siguiente paso es linkar este nuevo Role con un usuario, para ello crear un recurso `RoleBinding`. Ejecutar `kubectl explain rolebinding`

```yaml
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: developer-role-binding
  namespace: dev # solo se aplicarán los permisos en el namespace seleccionado
subjects: # información del usuario, es una lista porque pueden ser varios
- kind: User
  name: dev-user
  apiGroup: rbac.authorization.k8s.io
roleRef:
  kind: Role
  name: developer-role
  apiGroup: rbac.authorization.k8s.io
```

Para verificar permisos:

```bash
# Crear Deployment
kubectl auth can-i create deployment

# Eliminar nodos
kubectl auth can-i delete node

# Impersonar otros usuarios para comprobar sus permisos
kubectl auth can-i create deployment --as dev-user --namespace test
```

### Cluster Roles

Los Roles y los RoleBindings son namespaced, es decir, solo aplican al namespace en el que se encuentren.

Los recursos en el clúster pueden ser namespaced (pod) o cluster scoped (node). Los Cluster Scoped resources no necesitan especificación del namespace.

Para ver la lista completa de cada tipo, ejecutar:

- Recursos Namespaced: `kubectl api-resources --namespaced=true`
- Recursos Cluster Scoped: `kubectl api-resources --namespaced=false`

Los `ClusterRoles` y `ClusterRoleBinding` son para recursos no namespaced (cluster scoped). Por ejemplo, para gestión de nodos, se crea un cluster role.

Los `ClusterRole` y `ClusterRoleBinding` se pueden utilizar también para recursos namespaced, y cuando se utilizan, aplica a todos los namespaces del clúster.

Nota: aprender a crear todos estos recursos de forma imperativa, con comandos kubectl.

Acosumbrarse a impersonar a otros usuarios para comprobar si tienen permisos para hacer ciertas acciones.

NO hay forma de listar los usuarios del clúster, ya que por ejemplo para el usuario Jane:

- Si usas LDAP/AD, podría corresponder a un usuario real del directorio.
- Si usas OIDC (Keycloak, Azure AD, Okta, etc.), podría ser el username que entrega el proveedor de identidad.
- Si usas certificados cliente, podría ser el CN del certificado.
- Si no existe ningún usuario llamado jane, Kubernetes igualmente hará la comprobación RBAC para el nombre "jane".

### Service Accounts

Dos tipos de cuentas en kubernetes:

- User: identidad de una persona (daniel, jane, etc.).
- ServiceAccount: identidad de un proceso o aplicación (jenkins, argocd, prometheus, etc.).
  - Aplicaciones dentro del clúster.
  - Aplicaciones fuera del clúster.

Los usuarios representan personas y vienen de sistemas externos (LDAP, OIDC, certificados). Las ServiceAccounts representan aplicaciones y son gestionadas por Kubernetes.

Una ServiceAcount es una identidad asociada a un Servicio, contiene un token que es lo que se manda al api server para autenticar el servicio.

Por defecto, cuando un clúster de k8s se arranca de cero, se crea una service account "default" en cada namespace. Automáticamente cuando se crea un pod, se le asigna la service account default (`.spec.serviceAccountName: default`).

La ServiceAccount se monta automáticamente como un volumen "proyected" dentro del pod, se monta en el directorio **/var/run/secrets/kubernetes.io/serviceaccount**. Si listamos el contenido, veremos el token de la service account. Para observar donde está montado, ejecutar el comando `kubectl describe pod`, y mirar en Mounts.

La ServiceAccount "default" viene con muchas limitaciones, se puede modificar.

Se pueden gestionar las ServiceAccounts desde `kubectl`.

Kubernetes automáticamente crea un token de corta duración del ServiceAccount y lo monta en el volumen del pod. El Kubelet automáticamente rota este token, y el token está ligado a la vida del pod, por lo que expira cuando se elimina el pod.

Se puede especificar que no se cree el token del serviceaccount ni se monte automáticamente en el pod, poniendo `automountServiceAccountToken: false` en el YAML del ServiceAccount. También se puede poner esto en el yaml del pod, y aplicará solo a ese pod.

Para las herramientas fuera del clúster que tengan que interactuar con kubernetes, hay que crear un token de una service account manualmente, ejecutar el comando `kubectl create token pipeline-sa --duration 2h`. La duración por defecto es de 1h. Este token se puede pasar a la api de kubernetes en un curl en el header como Authorization Bearer Token.

A las ServiceAccount se les asignan Roles y/o ClusterRoles con RoleBindings/ClusterRoleBindings.

### Image Security

En la sección `image` de un Pod, si solo se pone el nombre y nada más (ejemplo: `nginx`), automáticamente se pone el prefijo `library/nginx`. Ese prefijo es el nombre de la cuenta por defecto donde se almacenan las imágenes oficiales de Docker.

Ahora falta el registro de imágenes, que es otro prefijo: si no se especifica, se asume por defecto que es `docker.io/library/nginx`, es decir, ese docker.io. Hay otros registros que también son muy famosos y utilizados. Por tanto la nomenclatura es: `registro|user/account|image/repository`

Se puede tener un registro de imágenes interno y privado, y que los nodos worker descarguen las imágenes de ese registro. Para que se puedan autenticar contra el registro, hay que tener un Secret de tipo `docker-registry`, este secreto contiene: nombre del servidor, username, password y email del usuario con el que se hará login al registro privado. Tras crear este secreto, hay que indicarlo en el yaml del pod: `.spec.imagePullSecrets[].name`

NOTA. No se necesita crear ese Secret tipo docker-registry (`kubernetes.io/dockerconfigjson) en todos los nodos worker, tiene que existir en el namespace del pod que referencia al docker registry privado.

NOTA. Este Secret se puede asociar a una ServiceAccount (ej: sa:default) para que los nuevos pods que utilicen esa ServiceAccount reciban automáticamente la referencia al secreto, de esta forma no sería necesario definir el imagePullSecrets.

NOTA. El imagePullSecrets resuelve la autenticación, pero los nodos worker necesitan conectividad de red con el registry y confiar en su certificado TLS.

### Security Contexts

Se puede elegir configurar las opciones de seguridad a nivel de Pod o a nivel de contenedor; si se hace a nivel de Pod, aplicará a todos los contenedores del Pod; si se hace a nivel de contenedor, aplicará solo a ese contenedor, y si se hace en ambas, el de contenedor sobreescribirá al de pod.

En el pod: `.spec.securityContext.*`.

En el contenedor: `.spec.containers[].securityContext.*`

Para agregar Capabilities (Linux Capabilites) al pod/contenedor: `.spec.containers[].securityContext.capabilities.add: ["MAC_ADMIN"]`

Recomendado aplicar `securityContext` a nivel de contenedor: principio de mínimo privilegio: cada contenedor recibe solo los permisos que realmente necesita.

NOTA. A nivel de Pod no se pueden añadir capabilities, esto solo se puede a nivel de contenedor.

### Network Policy

Ver: [Network Policies](https://kubernetes.io/docs/concepts/services-networking/network-policies/)

Dos direcciones del tráfico: ingress traffic y egress traffic:

- **Ingress**: Todo el tráfico entrante.
- **Egress**: Todo el tráfico saliente.

**Kubernetes por defecto está configurado en modo "All Allow"**, es decir, para permitir que cada pod pueda comunicarse con cualquier otro pod del clúster.

Las NetworkPolicy son objetos de kubernetes que permiten definir reglas de tráfico en pods para que solo se puedan comunicar con determinados pods. Para aplicar NetworkPolicies a Pods, se utilizan labels and selectors, al igual que los Deployments y los Services.

- **podSelector**: campo para hacer link con los pods a aplicar la NetworkPolicy.
- **policyTypes**: campo para definir si las políticas a aplicar son Ingress, Egress o ambas. Si no se pone nada, por defecto se pondrá siempre Ingress, y solo se pondrá Egress si se define alguna regla Egress. Si no se define nada Ingress y solo Egress, se bloqueará todo el ingress.
- **ingress**: campo para definir reglas de ingress. Se definen los puertos (.ports) y las fuentes (.from). Las fuentes pueden ser especificadas mediante: ipBlock, namespaceSelector, podSelector.
- **egress**: campo para definir reglas de egress. Se definen los puertos (.ports) y los destinos (.to). Los destinos pueden ser especificados mediante: ipBlock, namespaceSelector, podSelector.

NOTAS:

- A la hora de definir ipBlock, deben ser IPs que estén fuera del clúster, ya que las IPs de los pods son efímeras e impredecibles.
- Ojo que en los selectors (namespaceSelector y podSelector) se puede definir matchLabels o matchExpressions.
- Poner `.spec.podSelector: {}` selecciona todos los Pods. Poner `.spec.ingress: - {}` Acepta todo el tráfico ingress.
- A la hora de definir los puertos, se puede poner un rango: `.ports[].port: 32000` y `.ports[].endPort: 32767`.
- El uso de NetworkPolicies depende del CNI utilizado en kubernetes (network solution). Ejemplo: Calico soporta netpol, pero Flannel no: se podrán crear, pero no se aplicarán.
- Para espeficiar un namespace en el namespaceSelector, poner: `.namespaceSelector.matchLabels: kubernetes.io/metadata.name: namespace-name`
- Para permitir tráfico DNS saliente, hay que poner el puerto 53 a los protocolos TCP y UDP.

NOTA IMP. Al definir reglas ingress/egress, en el from/to, si se ponen varias reglas bajo un único guion es una operación AND; si se ponen varios guiones, es un OR. Ejemplo: si en un ingress tienes un podSelector en un guion y luego un namespaceSelector sin guion, es un AND y seleccionará por ambas condiciones; si cada uno tiene su guion, es un OR, y seleccionará todo lo que cumpla una o la otra condición.

### Custom Resource Definitions (CRDs)

El Deployment Controller es un programa escrito en go que viene ya por defecto con kubernetes y continuamente monitoriza el estado de todos los deployments del clúster y gestiona su ciclo de vida. Aquí el Resource sería el Deployment, y el Controller sería el Deployment Controller.

Con Kubernetes vienen ya instalados muchos controller, el correspondiente a cada Resource (CronJobs, Services, etc.)

Se puede crear Resources personalizados: Custom Resources (CRs) + Custom Controller.

Para crear Custom Resources, primero necesitamos crear Custom Resource Definition (CRD). Un CRD representa un recurso que puede ser expuesto en el API Server.

Ver el siguiente enlace: [Extend the Kubernetes API with CustomResourceDefinitions](https://kubernetes.io/docs/tasks/extend-kubernetes/custom-resources/custom-resource-definitions/)

```yaml
apiVersion: apiextensions.k8s.io/v1
kind: CustomResourceDefinition
metadata:
  name: flighttickets.flights.com
spec:
  scope: Namespaced # Cluster
  group: flights.com # Es el API Group del custom resource
  names:
    kind: FlightTicket # El nuevo Resource
    singular: flightticket
    plural: flighttickets
    shortNames:
      - ft
  versions:
    - name: v1
      served: true
      storage: true
      schema:
        openAPIV3Schema:
          # Definir el esquema válido para que luego desde el yaml del custom resource,
          # se puedan crear ok los parámetros del resource (.spec, etc.)
```

Ahora que tenemos el CRD creado, se podrán crear Custom Resources `FlightTicket` correctamente, y se guardarán en el ETCD. Sin embargo, no ocurrirá nada, porque no hay un Controller implementado en el clúster, por tanto de momento estos CR no hacen nada.

El Controller monitoriza constantemente el ETCD en búsqueda de los Resources que gestiona, con el objetivo de realizar las acciones para las que se haya configurado ese Controller.

Los Controllers son programas escritos en GO. Ver el [sample-controller](https://github.com/kubernetes/sample-controller) de kubernetes. Se ejecutan en Pods dentro del propio clúster de Kubernetes. Están monitorizando constantemente el ETCD para analizar sus resources, y ante cambios ejecutan las acciones pertinentes. Ejemplo: ArgoCD Application Controller.

Un CRD no necesita obligatoriamente un Controller. Un Controller puede gestionar varios tipos de recursos. Varios Controllers pueden observar el mismo tipo de recurso. Un mismo controller puede ejecutarse con varias réplicas para HA.

Relación entre CRD, CR y Controller:

- **CRD**. Define un nuevo tipo de recurso dentro de la API de Kubernetes.
- **CR**. Es una instancia de ese recurso, creada a partir del CRD.
- **Controller**. Es un proceso que observa recursos y ejecuta lógica para reconciliar el estado deseado con el real.

NOTA. Diferencia entre Controller y Operator. Un Operator es un Controller especializado que incorpora conocimiento operativo sobre una aplicación o sistema.

- **Controller**. Es un proceso que observa recursos de Kubernetes y ejecuta un bucle de reconciliación para mantener el estado real alineado con el estado deseado.
- **Operator**. Es un patrón de software que utiliza uno o varios Controllers, normalmente junto con CRDs, para automatizar la administración de aplicaciones complejas. Puede encargarse de:
  - Instalación y configuración.
  - Actualizaciones de versiones.
  - Gestión del ciclo de vida.
  - Recuperación ante fallos.
  - Operaciones específicas de la aplicación.
  Ejemplo: Strimzi Kafka Operator gestiona clústeres Kafka mediante recursos personalizados como Kafka.

---

## Sección 8 - Storage

### Storage in Docker

Cuando se instala Docker, se crean todos los recursos en la carpeta `/var/lib/docker`. Aquí es donde Docker guarda todos sus datos.

Cuando Docker construye imágenes, lo hace con una Layered Architecture, es decir, **arquitectura por capas**. **Cada línea del Dockerfile genera una layer en la imagen docker generada**. Si se genera otra imagen nueva que tiene layers iguales a las de otro Dockerfile, se aprovecha la caché de docker, para construir las imágenes más rápido.

Las layers generadas en docker build son de solo lectura. Cuando se ejecuta docker run, docker crea una layer adicional con permisos de escritura, en la que se guardan los datos generados por el contendor o por el usuario, en ese contenedor; cuando el contenedor muere, esa layer de escritura también muere.

Las layers de lectura son usadas por todos los contenedores que utilicen esa imagen. Si se quiere modificar algo de las layer de lectura, se puede, pero docker crea una copia de lo que vas a modificar y la pone en la layer de escritura, para que no afecte a otros contenedores que están utizando las layers de lectura, esto se llama **COPY-ON-WRITE**.

Para persistir los datos creados en la imagen de read-write, hay que crear un volumen: docker create volume volume_name, que se guarda en /var/lib/docker/volumes, y luego hay que montar este volumen dentro de los contenedores: docker run -v volume_name:/var/lib/mysql mysql. Si no se ha creado ese volume_name, docker lo creará automáticamente. Esto es **volume mounting**.

También se puede montar otro directorio local como volumen: docker run -v /data/mysql:/var/lib/mysql mysql. Esto se llama **bind mounting**.

Hay **dos tipos de mounts**: **volume mounting** (montar volumen de docker) y **bind mounting** (montar directorio existente como volumen).

Los responsables de gestionar toda esta arquitectura son los **storage drivers**, se usa uno en función del sistema operativo del host. Ejemplos: AUFS, ZFS, BTRFS, Device Mapper, Overlay, Overlay2. Por ejemplo para ubuntu se usa UFS. Se encargan de gestionar los contenedores, las layers de las imágenes, etc.

Los volúmenes no son gestionados por los storage drivers, sino por los volume drivers plugins. El default volume driver plugin es `Local`. Ayuda a crear un volumen en el docker host y almacenar sus datos en /var/lib/docker/volumes. Otros volume storage plugins: Azure File Storage, Convoy, DigitalOcean Block Storage, Flocker, gce-docker, GlusterFS, NetApp, RexRay, Portworx, VMWare vSphere Storage. En el comando docker run se puede especificar el volume driver con `--volume-driver`.

### CSI - Container Storage Interface

CRI (Container Runtime Interface) es un estándar que define cómo una solución de orquestación (kubernetes) se comunica con el container runtime (docker). Ejemplos de Container Runtimes: rkt, containerD, cri-o.

CNI (Container Networking Interface) es lo mismo pero para el Networking. Calico, Flannel, Cilium, etc.

CSI (Container Storage Interface) es lo mismo pero para el Storage. Sirve para soportar varias soluciones de almacenamiento. CSI no es de kubernetes, es un estándar univesal. Los estándares definidos en CSI deben ser implementados y respetados por el storage driver.

### Volumes

A la hora de definir volúmenes en la spec de un Pod, se puede poner hostPath, y se indica en la ruta del nodo en la que se guardarán los datos, pero esto no se recomienda.

Cada proveedor de almacenamiento (NFS, Ceph, AWS EBS, etc.) tiene sus propias estrategias de gestionar el almacenamiento en el clúster. **Es importante saber que en la spec de un pod cambia la forma de definir los volúmenes en función el proveedor de almacenamiento utilizado**; sin embargo, esto está deprecado para los volume pluings in-tree (aws, azure, etc.): Kubernetes ahora redirecciona sus operaciones al driver CSI correspondiente

Listado de Volume Plugins:
- AzureFile
- CephFS
- CSI
- FC
- FlexVolume
- HostPath
- iSCSI
- NFS
- RBD
- VsphereVolume
- PortworxVolume

### Persistent Volumes

Para administrar los volúmenes de todos los pods de forma centralizada, se utilizan los persistent volumes. Son volúmenes que siempre están activos en el clúster, para ser utilizados por los pods que lo requieran (a través de los pvc).

Ejecutar `kubectl explain pv.spec --recursive`

Ver [documentaciónd de PV y PVC](https://kubernetes.io/docs/concepts/storage/persistent-volumes)

Un PV puede tener una clase, que se especifica en `.spec.storageClassName`. Un PV con una clase particular solo puede ser enlazado a PVCs solicitando esa clase. Un PV sin clase solo puede ser enlazado a PVCs que no soliciten clase. Si no se quiere poner storageClass hay que indicarlo a vacío (`.spec.storageClassName: ""`), ya que si no se pondrá la por defecto.

Tipos de volúmenes persistentes. Son implementados como plugins. Kubernetes soporta los siguientes plugins. Los de aws, azure, gce, etc., no.
- csi
- fc
- hostPath
- iscsi
- local
- nfs

```yaml
apiVersion: v1
kind: PersistentVolume
metadata:
  name: volume
spec:
  accessModes:
  - ReadWriteOnce # RWO: El volumen puede ser montado con permisos de lectura-escritura solo por un nodo, y los pods de ese nodo pueden acceder.
  - ReadWriteOncePod # RWOP: Igual pero solo puede acceder el propio pod, no el resto
  - ReadOnlyMany # ROX: El volumen puede ser montado con permisos de lectura por cualquier nodo
  - ReadWriteMany # RWX: El volumen puede ser montado con permisos de lectura-escritura por cualquier nodo
  capacity:
    storage: 1Gi
  volumeMode: Filesystem # o Block. Filesystem es el por defecto, y monta el volumen como un directorio. Block presenta el volumen al pod en block raw device, es útil para rapidez, pero el pod tiene que saber cómo gestionarlo, renta en Bases de datos, sistemas de almacenamiento, aplicaciones que gestionan sus propios bloques de datos
  persistentVolumeReclaimPolicy: Retain # Recycle, o Delete. Este campo determina qué ocurre con el PV cuando se elimina el PVC asociado: si se elimina el pvc, el pv, los datos, el almacenamiento físico, si permite reutilizar el volumen, etc. Retain: elimina el pvc, y no el resto. Delete: Elimina todo y no permite reutilizar el volumen. Recycle: no recomendado.
  storageClassName: slow
  mountOptions: csi # | iscsi | nfs. Permite definir opciones adicionales cuando el pv se monta en el nodo. Hay varias opciones, dependen del sistema de archivos y del driver de almacenamiento. - hard, - nfsvers=4.1, - noatime
  hostPath: /ruta # no recomendado, utilizar una opción del proveedor de almacenamiento. Ejemplo para NFS:
  nfs:
    path: /tmp
    server: 172.17.0.2
```

### Persistent Volume Claims

Cada PVC está atado a un único PV. La provisión de pvc puede ser estática o dinámica (storageClass configurada). El binding se realiza en función de lo solicitado por el pvc: sufficient capacity, access modes, volume modes, storage class. La storageclass intenta encontrar un pv que encaje con lo que requiere el pvc. Igualmente se pueden utilizar labels y selectors para hacer el binding. Como la relación entre PV y PVC es 1 a 1, aunque en el PV quede más espacio que lo solicitado por el PVC, no entrarán otros pvc.

```yaml
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: pvc
spec:
  accessModes: # igual que en pv
  capacity:
    storage: 1Gi
  volumeMode: # igual que en pv
  volumeName: my-volume # Nombre del PV para enganchar manualmente.
  storageClassName: slow
  resources:
    requests:
      storage: 8Gi
```

### Storage Class

Las storage classes sirven para crear automáticamente PV referenciados por PVCs. En el yaml del PVC hay que poner la storage class a utilizar y, cuando el pod referencie al nombre del pvc que va a montar como volumen, la storage class del pvc se encargará de crear automáticamente el pv.

En el caso de una storage class con google-storage como provisioner, cuando se cree un pvc que la use, automáticamente se creará el recurso en gce, es decir el PV se crea automáticamente y se engancha con el PVC.

Hay un provisioner por cada volume driver, por tanto se puede tener una storage class para google, otra para azure, para aws, etc.

Para configurar una storage class como la por defecto del clúster, hay que poner en su yaml la anotación `storageclass.kubernetes.io/is-default-class` a true.

```yaml
apiVersion: storage.k8s.io/v1
kind: StorageClass
metadata:
  name: low-latency
  annotations:
    storageclass.kubernetes.io/is-default-class: "false"
provisioner: csi-driver.example-vendor.example # El provisioner determina qué volume plugin es usado para provisionar PVs.
reclaimPolicy: Retain # default value is Delete
allowVolumeExpansion: true
mountOptions:
  - discard # this might enable UNMAP / TRIM at the block storage layer
volumeBindingMode: WaitForFirstConsumer
parameters:
  guaranteedReadWriteLatency: "true" # provider-specific
```

Los in-tree drivers son controladores de almacenamiento de kuberentes que están integrados directamente en el código fuente de kubernetes. Para entenderlos hay que compararlos directamente con los CSI drivers, que son el mecanismo moderno de integración con sistemas de almacenamiento. Por tanto:

- In-tree drivers: integrados en kubernetes. Ejemplos: NFS (kubernetes.io/nfs), HostPath (kubernetes.io/host-path), Local Persisten Volumes (kubernetes.io/local-volume), etc.
- CSI drivers: externos a kubernetes. Ejemplos: AWS EBS (ebs.csi.aws.com), AWS EFS (efs.csi.aws.com), Azure Disk (disk.csi.azure.com), Azure Files (files.csi.azure.com)

Por ejemplo para AWS, en la storage class antes con in-tree se ponía provisioner: kubernetes.io/aws-ebs, y ahora con csi-drivers se pone provisioner: ebs.csi.aws.com. El provisionador es un driver CSI externo que debe estar instalado y configurado en el clúster.

En ambos casos (in-tree vs csi drivers) un usuario puede solicitar almacenamiento mediante un PVC. La diferencia está en qué componente se encarga de aprovisionar y gestionar el volumen.

### In-tree Drivers

| Driver / Plugin | Tecnología | Entorno habitual |
|---|---|---|
| `nfs` | NFS | On-premise, NAS, almacenamiento compartido |
| `local` | Local Persistent Volumes | Bare Metal, Kubernetes on-premise |
| `hostPath` | Sistema de archivos local del nodo | Desarrollo, Minikube, laboratorios |
| `iscsi` | iSCSI | Cabinas SAN tradicionales, on-premise (legado) |
| `fc` | Fibre Channel | Cabinas SAN empresariales (legado) |
| `kubernetes.io/aws-ebs` | AWS Elastic Block Store | AWS EKS (legado, migrado a CSI) |
| `kubernetes.io/azure-disk` | Azure Managed Disks | Azure AKS (legado, migrado a CSI) |
| `kubernetes.io/gce-pd` | Google Persistent Disk | Google GKE (legado, migrado a CSI) |
| `kubernetes.io/vsphere-volume` | VMware vSphere Volumes | VMware vSphere (legado, migrado a CSI) |

### CSI Drivers

| Driver CSI | Tecnología | Entorno habitual |
|---|---|---|
| `ebs.csi.aws.com` | AWS Elastic Block Store | Amazon EKS |
| `efs.csi.aws.com` | AWS Elastic File System | Amazon EKS |
| `disk.csi.azure.com` | Azure Managed Disks | Azure AKS |
| `file.csi.azure.com` | Azure Files | Azure AKS |
| `pd.csi.storage.gke.io` | Google Persistent Disk | Google GKE |
| `csi.vsphere.vmware.com` | VMware vSphere | Kubernetes / OpenShift sobre VMware |
| `rbd.csi.ceph.com` | Ceph RBD (Block Storage) | Kubernetes on-premise, Ceph |
| `cephfs.csi.ceph.com` | CephFS (File Storage) | Kubernetes on-premise, Ceph |
| `openshift-storage.rbd.csi.ceph.com` | Ceph RBD | OpenShift Data Foundation (ODF) |
| `openshift-storage.cephfs.csi.ceph.com` | CephFS | OpenShift Data Foundation (ODF) |
| `nfs.csi.k8s.io` | NFS | On-premise, NAS |
| `smb.csi.k8s.io` | SMB / CIFS | Windows Server, Azure Files, NAS |
| `driver.longhorn.io` | Longhorn (Distributed Block Storage) | Kubernetes on-premise, Bare Metal |
| `csi.trident.netapp.io` | NetApp ONTAP / Trident | Entornos empresariales, SAN/NAS |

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

Se recomienda aprender todos los parámetros que se le pasa a cada componente del Control Plane.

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
