# Guía completa para el CKS — Certified Kubernetes Security Specialist

> **Autor (rol):** Kubestronaut y formador de Kubernetes.
> **Destinatario:** ingeniero de plataforma con experiencia en Kubernetes/OpenShift que viene del CKA.
> **Alcance:** los seis dominios del currículo vigente del CKS (revisión de octubre de 2024, sin cambios estructurales a fecha de 2026), con teoría, YAML listo para adaptar, comandos de verificación, trampas habituales y ejercicios resueltos.

---

## Índice

0. [Cómo usar esta guía](#0-cómo-usar-esta-guía)
1. [El examen: formato, requisitos y entorno](#1-el-examen-formato-requisitos-y-entorno)
2. [Preparación del terminal y del laboratorio](#2-preparación-del-terminal-y-del-laboratorio)
3. [La habilidad transversal: editar componentes del control plane sin romperlos](#3-la-habilidad-transversal-editar-componentes-del-control-plane-sin-romperlos)
4. [Dominio 1 — Cluster Setup (15 %)](#4-dominio-1--cluster-setup-15-)
5. [Dominio 2 — Cluster Hardening (15 %)](#5-dominio-2--cluster-hardening-15-)
6. [Dominio 3 — System Hardening (10 %)](#6-dominio-3--system-hardening-10-)
7. [Dominio 4 — Minimize Microservice Vulnerabilities (20 %)](#7-dominio-4--minimize-microservice-vulnerabilities-20-)
8. [Dominio 5 — Supply Chain Security (20 %)](#8-dominio-5--supply-chain-security-20-)
9. [Dominio 6 — Monitoring, Logging and Runtime Security (20 %)](#9-dominio-6--monitoring-logging-and-runtime-security-20-)
10. [Ejercicios integrados tipo examen (con solución)](#10-ejercicios-integrados-tipo-examen-con-solución)
11. [Plan de estudio de 8 semanas](#11-plan-de-estudio-de-8-semanas)
12. [Estrategia el día del examen](#12-estrategia-el-día-del-examen)
13. [Chuleta final (cheat sheet)](#13-chuleta-final-cheat-sheet)
14. [Recursos recomendados](#14-recursos-recomendados)

---

## 0. Cómo usar esta guía

El CKS no es un examen de "saber cosas de seguridad"; es un examen de **ejecutar cambios de seguridad correctos, rápido y sin romper el clúster**. Por eso esta guía está organizada así en cada dominio:

1. **Qué pide el currículo** (literal, para que sepas exactamente qué se evalúa).
2. **Fundamentos**: lo mínimo que tienes que entender para no aplicar recetas a ciegas.
3. **Práctica**: YAML y comandos que puedes reproducir en tu laboratorio.
4. **Verificación**: cómo comprobar que lo que has hecho funciona (en el examen nadie te lo dice).
5. **Trampas**: errores que he visto (y cometido) una y otra vez.

Mi recomendación: no leas la guía de corrido. Lee un dominio, monta el laboratorio, **escribe tú los YAML desde la documentación oficial** (no desde aquí) y usa esta guía como referencia para contrastar.

> 💡 **Regla de oro del CKS:** toda tarea tiene tres fases: *localizar* (qué clúster, qué nodo, qué fichero), *modificar* y *verificar*. La mayoría de puntos se pierden en la primera y la tercera, no en la segunda.

---

## 1. El examen: formato, requisitos y entorno

### 1.1 Ficha técnica

| Aspecto | Detalle |
| --- | --- |
| Tipo | 100 % práctico, en línea de comandos sobre clústeres reales |
| Duración | 2 horas |
| Nº de tareas | Habitualmente entre 15 y 17, con pesos distintos (≈ 4–13 % cada una) |
| Nota de corte | 67 % |
| Versión de Kubernetes | Sigue la última *minor* con un desfase de unas semanas tras cada release (v1.35 en agosto de 2026). **Compruébala en la web oficial antes de reservar.** |
| Prerrequisito | Haber aprobado el **CKA** antes de presentarte. Verifica en la página oficial de la Linux Foundation las condiciones exactas sobre su vigencia. |
| Incluye | Un reintento gratuito y dos sesiones del simulador **killer.sh** (cada sesión da 36 h de acceso al entorno) |
| Validez | 2 años |
| Supervisión | Remota, con PSI Secure Browser. Escritorio Linux remoto con terminal y navegador. |

### 1.2 Documentación permitida durante el examen

Una pestaña del navegador del escritorio remoto con acceso a:

- `kubernetes.io/docs`, `kubernetes.io/blog`, `github.com/kubernetes`
- Documentación de las herramientas del currículo (históricamente: **Trivy**, **Falco**, **etcd**, **AppArmor**; y, dado el currículo actual, previsiblemente también **Cilium**).

> ⚠️ La lista exacta cambia: revisa el *Candidate Handbook* y la página de "Resources allowed" la semana del examen. Aprende **dónde** está cada cosa en la doc: la búsqueda del sitio es lenta.

**Páginas de kubernetes.io que debes tener localizadas de memoria** (busca por estos términos):

| Tema | Término de búsqueda |
| --- | --- |
| NetworkPolicy | "Network Policies" |
| Ingress TLS | "Ingress" → sección TLS |
| RBAC | "Using RBAC Authorization" |
| Pod Security Admission | "Pod Security Admission" / "Enforce Pod Security Standards with Namespace Labels" |
| Pod Security Standards | "Pod Security Standards" |
| SecurityContext | "Configure a Security Context for a Pod or Container" |
| AppArmor | "Restrict a Container's Access to Resources with AppArmor" |
| Seccomp | "Restrict a Container's Syscalls with seccomp" |
| RuntimeClass | "Runtime Class" |
| Encriptación de Secrets | "Encrypting Confidential Data at Rest" |
| Audit | "Auditing" |
| ImagePolicyWebhook | "Admission Controllers" → ImagePolicyWebhook |
| ValidatingAdmissionPolicy | "Validating Admission Policy" |
| ServiceAccounts | "Configure Service Accounts for Pods" |
| CSR / usuarios | "Certificate Signing Requests" |
| Upgrade kubeadm | "Upgrading kubeadm clusters" |
| Kubelet config | "Set Kubelet Parameters Via A Configuration File" |

### 1.3 Cómo es el entorno

- Cada tarea indica **en qué contexto (clúster) trabajar**. Copia y ejecuta siempre el `kubectl config use-context ...` que te dan. Trabajar en el clúster equivocado = 0 puntos en esa tarea.
- Muchas tareas requieren entrar por `ssh` a un nodo (control plane o worker) y hacerte root con `sudo -i`. Al terminar, sal con `exit` hasta volver al host base: **los comandos `kubectl` se ejecutan desde el host base**, no desde los nodos (salvo que la tarea diga lo contrario).
- Copiar/pegar en el terminal: `Ctrl+Shift+C` / `Ctrl+Shift+V`.
- Tienes `kubectl` con alias `k` y autocompletado. Herramientas como `trivy`, `kube-bench`, `falco`, `crictl`, `jq`, `etcdctl` suelen estar instaladas donde hacen falta.
- El escritorio remoto tiene latencia. Teclea con calma y **prefiere comandos imperativos** a editar YAML largos.

### 1.4 Distribución de pesos y consecuencias para tu estudio

| Dominio | Peso | Comentario de profesor |
| --- | --- | --- |
| Cluster Setup | 15 % | NetworkPolicy, CIS (kube-bench), Ingress TLS, metadata, binarios |
| Cluster Hardening | 15 % | RBAC, ServiceAccounts, acceso a la API, upgrades. Lo más parecido al CKA |
| System Hardening | 10 % | Superficie del SO, AppArmor, seccomp |
| Minimize Microservice Vulnerabilities | 20 % | PSA/PSS, Secrets y cifrado en reposo, aislamiento (gVisor), cifrado pod-a-pod (Cilium) |
| Supply Chain Security | 20 % | Imágenes mínimas, SBOM, registros permitidos, firma, análisis estático |
| Monitoring, Logging and Runtime Security | 20 % | Falco, investigación de procesos, inmutabilidad, audit logs |

El 60 % del examen está en los tres últimos dominios. Pero **casi todas las tareas difíciles tocan el kube-apiserver** (audit, cifrado, ImagePolicyWebhook, admission plugins). Por eso dedico la sección 3 entera a esa habilidad.

---

## 2. Preparación del terminal y del laboratorio

### 2.1 Primeros 60 segundos del examen

```bash
# Normalmente ya existe alias k y autocompletado. Comprueba:
alias k
type _complete_alias 2>/dev/null; complete -p k

# Si no:
alias k=kubectl
complete -o default -F __start_kubectl k

# Atajos útiles
export do="--dry-run=client -o yaml"   # k run x --image=nginx $do > pod.yaml
export now="--force --grace-period 0"  # k delete pod x $now
```

`~/.vimrc` mínimo (YAML sin sorpresas):

```vim
set tabstop=2 shiftwidth=2 expandtab
set number
set autoindent
```

> 💡 Si pegas YAML en vim y se te "escalona" la indentación, haz `:set paste` antes de pegar y `:set nopaste` después.

### 2.2 Laboratorio recomendado

Necesitas un clúster **kubeadm** real (no kind, no k3s, no minikube) porque el examen manipula ficheros de `/etc/kubernetes/manifests`, el kubelet y el sistema operativo del nodo.

- **Mínimo:** 1 control plane + 1 worker, Ubuntu 22.04/24.04, containerd, Calico o Cilium como CNI (las NetworkPolicy no funcionan con Flannel).
- **Ideal:** dos clústeres; uno con Cilium para practicar cifrado y mutual auth, otro con Calico.
- Instala en el control plane: `kube-bench`, `trivy`, `falco`, `etcdctl`, `jq`, `apparmor-utils`.
- Instala gVisor (`runsc`) en el worker para practicar RuntimeClass.
- Haz **snapshots de las VM** antes de cada sesión: vas a romper el apiserver muchas veces y eso es bueno.

Plataformas de práctica:

- **killer.sh** (incluido con el examen): más difícil que el examen real. Si sacas > 60 % allí, vas bien.
- **Killercoda** (escenarios CKS gratuitos): ideal para repetir ejercicios cortos a diario.

---

## 3. La habilidad transversal: editar componentes del control plane sin romperlos

En un clúster kubeadm, el apiserver, controller-manager, scheduler y etcd son **static pods** definidos en `/etc/kubernetes/manifests/`. El kubelet vigila ese directorio y recrea el pod cuando cambias el fichero.

### 3.1 Procedimiento seguro (memorízalo)

```bash
ssh cluster1-controlplane1
sudo -i

# 1. Backup FUERA del directorio de manifests
cp /etc/kubernetes/manifests/kube-apiserver.yaml ~/kube-apiserver.yaml.bak

# 2. Editar
vim /etc/kubernetes/manifests/kube-apiserver.yaml

# 3. Esperar a que el pod se recree
watch crictl ps            # el contenedor kube-apiserver desaparece y vuelve con nuevo ID
# o
watch "crictl ps | grep apiserver"

# 4. Verificar
kubectl -n kube-system get pod -l component=kube-apiserver
kubectl get nodes
```

> ⚠️ **Nunca** dejes el backup dentro de `/etc/kubernetes/manifests/`. El kubelet intentará arrancar *ambos* ficheros como static pods.

### 3.2 Si el apiserver no vuelve

Ve por orden, de lo más rápido a lo más lento:

```bash
# a) ¿Existe el contenedor aunque esté fallando?
crictl ps -a | grep kube-apiserver
crictl logs <container-id>

# b) Logs de los pods aunque el contenedor ya no exista
ls /var/log/pods/ | grep apiserver
tail -n 50 /var/log/pods/kube-system_kube-apiserver-*/kube-apiserver/*.log

# c) Si ni siquiera se crea el contenedor (YAML inválido, volumen mal montado...)
journalctl -u kubelet --since "5 min ago" | grep -i apiserver
journalctl -u kubelet -f
```

Causas habituales:

| Síntoma | Causa típica |
| --- | --- |
| No aparece el contenedor, kubelet se queja de parsear el manifest | Error de YAML (indentación, tabulador, comilla) |
| Contenedor arranca y muere, log "no such file or directory" | El fichero referenciado por un flag existe en el host pero **no está montado** en el pod (falta `volumeMounts`/`volumes`) |
| Log "unknown flag" | Flag mal escrito (p. ej. `--audit-log-maxbackups` en lugar de `--audit-log-maxbackup`) |
| Contenedor arranca, pero tarda | Espera. Un apiserver tarda 30–90 s en estar listo. No toques nada durante ese tiempo |

### 3.3 Patrón de montaje de ficheros en el apiserver

Cada vez que un flag apunte a un fichero nuevo (audit policy, encryption config, admission config...), necesitas **volume + volumeMount**:

```yaml
spec:
  containers:
  - command:
    - kube-apiserver
    - --audit-policy-file=/etc/kubernetes/audit/policy.yaml
    # ...
    volumeMounts:
    - name: audit-config
      mountPath: /etc/kubernetes/audit
      readOnly: true
    - name: audit-logs
      mountPath: /var/log/kubernetes/audit
  volumes:
  - name: audit-config
    hostPath:
      path: /etc/kubernetes/audit
      type: DirectoryOrCreate
  - name: audit-logs
    hostPath:
      path: /var/log/kubernetes/audit
      type: DirectoryOrCreate
```

> 💡 Monta **directorios**, no ficheros sueltos: es más robusto (los editores que reemplazan el fichero rompen el bind mount de un fichero individual) y te sirve para varias tareas.

### 3.4 El kubelet es distinto

El kubelet **no** es un static pod: es un servicio systemd.

```bash
systemctl status kubelet
cat /var/lib/kubelet/config.yaml                # KubeletConfiguration (lo habitual en kubeadm)
cat /etc/systemd/system/kubelet.service.d/10-kubeadm.conf   # flags y ruta del config
cat /var/lib/kubelet/kubeadm-flags.env

# Tras editar:
systemctl daemon-reload   # solo si has tocado unit files
systemctl restart kubelet
systemctl status kubelet
```

---

## 4. Dominio 1 — Cluster Setup (15 %)

**Competencias del currículo:**

- Usar políticas de seguridad de red para restringir el acceso a nivel de clúster.
- Usar el CIS Benchmark para revisar la configuración de seguridad de los componentes (etcd, kubelet, kubedns, kube-apiserver).
- Configurar correctamente Ingress con TLS.
- Proteger los metadatos y endpoints de los nodos.
- Verificar los binarios de la plataforma antes de desplegarlos.

### 4.1 NetworkPolicy

#### Fundamentos que tienes que dominar

- Por defecto, **todo pod acepta tráfico de cualquiera y puede salir a cualquier sitio**.
- En cuanto un pod es seleccionado por una NetworkPolicy con `policyTypes: [Ingress]`, solo se permite el ingress explícitamente listado. Igual con `Egress`.
- Las políticas son **aditivas** (unión). No existen reglas "deny" en la API nativa: se deniega por omisión.
- Las respuestas a conexiones permitidas siempre se permiten (las políticas son *stateful*).
- La NetworkPolicy la implementa el **CNI**. Sin Calico/Cilium/etc. no hace nada.

#### La semántica que más puntos cuesta: AND vs OR

```yaml
# OR: dos elementos de la lista "from"
ingress:
- from:
  - namespaceSelector:
      matchLabels:
        team: frontend
  - podSelector:
      matchLabels:
        app: api
```

Permite: **cualquier pod** de namespaces con `team=frontend`, **o** pods `app=api` del **mismo namespace** que la política.

```yaml
# AND: un único elemento con los dos selectores
ingress:
- from:
  - namespaceSelector:
      matchLabels:
        team: frontend
    podSelector:
      matchLabels:
        app: api
```

Permite solo: pods `app=api` **que estén en** namespaces con `team=frontend`.

> 💡 Para seleccionar un namespace por nombre usa la etiqueta automática `kubernetes.io/metadata.name: <ns>`.

#### Patrones básicos

**Default deny total en un namespace:**

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: default-deny
  namespace: prod
spec:
  podSelector: {}
  policyTypes:
  - Ingress
  - Egress
```

**Permitir DNS** (siempre que hagas deny de egress, si no, nada resuelve nombres):

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-dns
  namespace: prod
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
      podSelector:
        matchLabels:
          k8s-app: kube-dns
    ports:
    - protocol: UDP
      port: 53
    - protocol: TCP
      port: 53
```

**Backend solo accesible desde frontend en el puerto 8080:**

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: backend-from-frontend
  namespace: prod
spec:
  podSelector:
    matchLabels:
      app: backend
  policyTypes:
  - Ingress
  ingress:
  - from:
    - podSelector:
        matchLabels:
          app: frontend
    ports:
    - protocol: TCP
      port: 8080
```

#### Verificación

```bash
k -n prod describe networkpolicy backend-from-frontend
k -n prod get pod -o wide --show-labels

# Prueba desde un pod con las etiquetas adecuadas
k -n prod run tmp --rm -it --image=busybox:1.36 --labels app=frontend -- \
  wget -qO- -T 2 http://<ip-backend>:8080

# Y desde uno sin ellas (debe fallar por timeout)
k -n prod run tmp2 --rm -it --image=busybox:1.36 -- wget -qO- -T 2 http://<ip-backend>:8080
```

#### Trampas

- Olvidar `policyTypes` en egress: si solo pones reglas `egress` sin declarar `Egress`, Kubernetes lo infiere, pero si quieres un deny de egress **sin reglas**, debes declararlo.
- Etiquetas de namespace inexistentes: compruébalas con `k get ns --show-labels`.
- Usar `port` del Service en vez del `targetPort` del contenedor: la NetworkPolicy filtra **a nivel de pod**, así que usa el puerto del contenedor.

#### Cilium: más allá de la NetworkPolicy estándar

Si el clúster usa Cilium, puedes encontrarte `CiliumNetworkPolicy` (namespaced) o `CiliumClusterwideNetworkPolicy`. Diferencias que conviene conocer: reglas L7 (HTTP, DNS), reglas por FQDN (`toFQDNs`), entidades (`toEntities: [world, kube-apiserver, host]`) y reglas de deny explícitas (`ingressDeny`/`egressDeny`).

```yaml
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: api-get-only
  namespace: prod
spec:
  endpointSelector:
    matchLabels:
      app: backend
  ingress:
  - fromEndpoints:
    - matchLabels:
        app: frontend
    toPorts:
    - ports:
      - port: "8080"
        protocol: TCP
      rules:
        http:
        - method: GET
          path: "/api/.*"
```

### 4.2 CIS Benchmark con kube-bench

#### Qué es

El CIS Kubernetes Benchmark es una lista de controles de configuración (flags, permisos de ficheros, configuración del kubelet...). **kube-bench** (Aqua Security) los automatiza.

```bash
# En el control plane
kube-bench run --targets master
kube-bench run --targets master --check 1.2.20     # un control concreto

# En un worker
kube-bench run --targets node

# Filtrar fallos
kube-bench run --targets master | grep -E "^\[FAIL\]"
```

Cada `[FAIL]` va acompañado de una sección **Remediations** con el comando o el cambio exacto. Léela: el examen suele pedir "arregla los controles X, Y, Z" y la remediación te lo da hecho.

#### Hallazgos típicos y su arreglo

**kube-apiserver** (`/etc/kubernetes/manifests/kube-apiserver.yaml`):

| Control | Cambio |
| --- | --- |
| Profiling deshabilitado | `--profiling=false` |
| Autorización correcta | `--authorization-mode=Node,RBAC` (nunca `AlwaysAllow`) |
| Admission NodeRestriction | `--enable-admission-plugins=NodeRestriction,...` |
| Verificar cert del kubelet | `--kubelet-certificate-authority=/etc/kubernetes/pki/ca.crt` |
| Auditoría | `--audit-log-path`, `--audit-log-maxage`, `--audit-log-maxbackup`, `--audit-log-maxsize` |

**kube-controller-manager:**

| Control | Cambio |
| --- | --- |
| Profiling | `--profiling=false` |
| Credenciales por controlador | `--use-service-account-credentials=true` |
| GC de pods terminados | `--terminated-pod-gc-threshold=10` (o el valor que pidan) |
| Escuchar solo en localhost | `--bind-address=127.0.0.1` |

**kube-scheduler:** `--profiling=false`, `--bind-address=127.0.0.1`.

**etcd** (`/etc/kubernetes/manifests/etcd.yaml`): `--client-cert-auth=true`, `--peer-client-cert-auth=true`, `--auto-tls=false`, `--peer-auto-tls=false`. Directorio de datos con propietario `etcd:etcd` y permisos `700`:

```bash
chmod 700 /var/lib/etcd
# Si el control lo pide y existe el usuario:
chown -R etcd:etcd /var/lib/etcd
```

**kubelet** (`/var/lib/kubelet/config.yaml`):

```yaml
apiVersion: kubelet.config.k8s.io/v1beta1
kind: KubeletConfiguration
authentication:
  anonymous:
    enabled: false          # sin peticiones anónimas al kubelet
  webhook:
    enabled: true           # delega autenticación en el apiserver
  x509:
    clientCAFile: /etc/kubernetes/pki/ca.crt
authorization:
  mode: Webhook             # nunca AlwaysAllow
readOnlyPort: 0             # cierra el puerto 10255 sin autenticación
protectKernelDefaults: true
rotateCertificates: true
serverTLSBootstrap: true
```

```bash
systemctl restart kubelet && systemctl status kubelet
```

**Permisos de ficheros** (controles 1.1.x y 4.1.x):

```bash
chmod 600 /etc/kubernetes/manifests/*.yaml
chown root:root /etc/kubernetes/manifests/*.yaml
chmod 600 /var/lib/kubelet/config.yaml
chmod 600 /etc/kubernetes/admin.conf /etc/kubernetes/super-admin.conf 2>/dev/null
stat -c '%a %U:%G %n' /etc/kubernetes/manifests/*
```

> ⚠️ Tras aplicar cambios, **vuelve a ejecutar kube-bench con `--check`** para demostrarte que el control pasa. Y comprueba que el componente sigue vivo.

### 4.3 Ingress con TLS

```bash
# Certificado autofirmado (en el examen normalmente te lo dan)
openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout tls.key -out tls.crt -subj "/CN=secure.example.com"

k -n web create secret tls secure-tls --cert=tls.crt --key=tls.key
```

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: secure-ingress
  namespace: web
  annotations:
    nginx.ingress.kubernetes.io/ssl-redirect: "true"   # HTTP → HTTPS (ingress-nginx)
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - secure.example.com
    secretName: secure-tls
  rules:
  - host: secure.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: web-svc
            port:
              number: 80
```

**Verificación:**

```bash
k -n ingress-nginx get svc        # localiza el NodePort HTTPS, p. ej. 31443
curl -kv https://secure.example.com:31443 --resolve secure.example.com:31443:<IP-nodo>
# Revisa en la salida: "subject: CN=secure.example.com"
```

> ⚠️ Si `curl` devuelve el certificado "Kubernetes Ingress Controller Fake Certificate", el Secret no se está usando: revisa namespace del Secret (debe ser el del Ingress), `hosts` coincidente con `rules.host` y el tipo `kubernetes.io/tls`.
> 💡 Gateway API: la terminación TLS va en el `listener` del `Gateway` (`protocol: HTTPS`, `tls.mode: Terminate`, `certificateRefs`). Conócelo, porque es la API de futuro; el currículo actual sigue diciendo "Ingress".

### 4.4 Proteger los metadatos y endpoints de los nodos

**Metadatos de la nube.** En AWS/GCP/Azure, cualquier pod puede pedir `http://169.254.169.254/` y, si el nodo tiene un rol de IAM, robar credenciales temporales. Mitigaciones: IMDSv2 con *hop limit* = 1 (en AWS), Workload Identity/IRSA, y en Kubernetes una NetworkPolicy de egress:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: deny-metadata
  namespace: prod
spec:
  podSelector: {}
  policyTypes:
  - Egress
  egress:
  - to:
    - ipBlock:
        cidr: 0.0.0.0/0
        except:
        - 169.254.169.254/32
```

Y si algunos pods sí deben acceder (p. ej. `role: metadata-accessor`), añade **otra** política que lo permita solo para ellos:

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-metadata
  namespace: prod
spec:
  podSelector:
    matchLabels:
      role: metadata-accessor
  policyTypes:
  - Egress
  egress:
  - to:
    - ipBlock:
        cidr: 169.254.169.254/32
```

**Endpoints de los nodos.** Puertos que debes saber de memoria:

| Puerto | Componente | Nota de seguridad |
| --- | --- | --- |
| 6443 | kube-apiserver | Único que debería ser accesible desde fuera del control plane |
| 2379-2380 | etcd | Solo desde el apiserver / peers de etcd |
| 10250 | kubelet API | Requiere autenticación (anonymous: false + webhook) |
| 10255 | kubelet read-only | Debe estar cerrado (`readOnlyPort: 0`) |
| 10257 | controller-manager | Solo localhost |
| 10259 | scheduler | Solo localhost |
| 30000-32767 | NodePorts | Exposición de servicios |

```bash
ss -tlnp | grep -E '6443|2379|10250|10255|10257|10259'
curl -sk https://localhost:10250/pods     # debe devolver 401 Unauthorized
curl -s http://localhost:10255/pods       # debe fallar (conexión rechazada)
```

### 4.5 Verificar binarios de la plataforma

```bash
# Versión instalada
kubelet --version
kubectl version --client
kubeadm version -o short

# Comparar el hash de un binario descargado con el publicado
VERSION=v1.35.0
curl -LO "https://dl.k8s.io/release/${VERSION}/bin/linux/amd64/kubectl"
curl -LO "https://dl.k8s.io/release/${VERSION}/bin/linux/amd64/kubectl.sha256"
echo "$(cat kubectl.sha256)  kubectl" | sha256sum --check

# Con sha512 (los tarballs del CHANGELOG publican sha512)
sha512sum kubernetes-server-linux-amd64.tar.gz
```

**Ejercicio típico:** "en `/opt/binaries` hay kube-apiserver, kubelet y kubectl; borra los que no coincidan con los hashes oficiales". Haz `sha512sum *` y compara con la lista que te dan (o con el CHANGELOG de la versión en `github.com/kubernetes`).

> 💡 Para comparar visualmente hashes largos: `sha512sum fichero | cut -c1-20` y busca esos 20 caracteres en el texto de referencia.

**Binario dentro de un contenedor en ejecución:**

```bash
crictl ps | grep kube-apiserver
crictl inspect <id> | jq .info.pid
sha512sum /proc/<PID>/root/usr/local/bin/kube-apiserver
```

---

## 5. Dominio 2 — Cluster Hardening (15 %)

**Competencias del currículo:**

- Usar RBAC para minimizar la exposición.
- Tener cuidado con las ServiceAccounts: deshabilitar las por defecto, minimizar permisos en las nuevas.
- Restringir el acceso a la API de Kubernetes.
- Actualizar Kubernetes para evitar vulnerabilidades.

### 5.1 RBAC

#### Modelo mental

- **Role / ClusterRole** = qué se puede hacer (verbos sobre recursos).
- **RoleBinding / ClusterRoleBinding** = quién (User, Group, ServiceAccount) y dónde.
- Un **RoleBinding puede referenciar un ClusterRole**: concede esos permisos *solo en el namespace del binding*. Es la forma limpia de reutilizar roles.
- RBAC es solo aditivo. No hay "deny".

```bash
# Imperativo: rápido y sin errores de indentación
k -n dev create role pod-reader --verb=get,list,watch --resource=pods
k -n dev create rolebinding jane-pod-reader --role=pod-reader --user=jane

k -n dev create sa ci-bot
k -n dev create rolebinding ci-bot-edit --clusterrole=edit --serviceaccount=dev:ci-bot

# Restringir a nombres concretos
k -n dev create role cm-one --verb=get --resource=configmaps --resource-name=app-config

# Subrecursos
k -n dev create role logs --verb=get --resource=pods/log
```

#### Comprobación (lo más importante del dominio)

```bash
k auth can-i list secrets -n dev --as jane
k auth can-i '*' '*' --as system:serviceaccount:dev:ci-bot -n dev
k auth can-i --list --as system:serviceaccount:dev:ci-bot -n dev

# ¿Quién tiene un binding a un rol dado?
k get rolebindings,clusterrolebindings -A -o wide | grep -i <nombre>
```

#### Permisos peligrosos (equivalentes a ser admin)

| Permiso | Por qué es peligroso |
| --- | --- |
| `get/list/watch` sobre `secrets` | Lee tokens y credenciales. `list` también devuelve el contenido |
| `create` sobre `pods` (o Deployments, Jobs...) | Puede montar cualquier SA del namespace, hostPath, privileged... |
| `create` sobre `pods/exec`, `pods/attach` | Ejecución dentro de pods existentes |
| `escalate`, `bind` sobre roles | Saltarse la protección anti-escalada de RBAC |
| `impersonate` | Actuar como otro usuario/grupo/SA |
| `get` sobre `nodes/proxy` | Acceso directo a la API del kubelet |
| `update` sobre `certificatesigningrequests/approval` | Emitir certificados de cliente |
| Wildcards `*` | Incluyen recursos futuros |

**Tarea típica:** "la SA X tiene demasiados permisos; deja solo los necesarios". Pasos: `can-i --list`, localizar bindings, editar el Role (no borres el Role si otros lo usan: crea uno nuevo), verificar con `can-i`.

### 5.2 ServiceAccounts

Hechos clave en Kubernetes moderno:

- Cada namespace tiene una SA `default`; todo pod sin `serviceAccountName` la usa.
- Desde 1.24 **no se generan Secrets de token automáticamente**. Los pods reciben un **token proyectado**, de vida limitada y ligado al pod (audiencia, expiración), montado en `/var/run/secrets/kubernetes.io/serviceaccount/token`.
- Los Secrets de tipo `kubernetes.io/service-account-token` creados a mano son **tokens de larga duración**: evítalos.

```bash
k -n dev create token ci-bot --duration=10m      # token temporal vía TokenRequest
```

**Deshabilitar el automontaje del token:**

```yaml
# A nivel de SA (afecta a todos los pods que la usen)
apiVersion: v1
kind: ServiceAccount
metadata:
  name: default
  namespace: dev
automountServiceAccountToken: false
---
# A nivel de Pod (tiene prioridad sobre la SA)
apiVersion: v1
kind: Pod
metadata:
  name: app
  namespace: dev
spec:
  serviceAccountName: app-sa
  automountServiceAccountToken: false
  containers:
  - name: app
    image: nginx:1.27
```

**Verificación:**

```bash
k -n dev exec app -- ls /var/run/secrets/kubernetes.io/serviceaccount   # debe fallar
k -n dev get pod app -o jsonpath='{.spec.automountServiceAccountToken}'
```

> ⚠️ `serviceAccountName` es inmutable en un pod: si te piden cambiarlo, edita el Deployment (o recrea el pod con `k replace --force -f`).

Buenas prácticas que el examen premia: una SA por aplicación, ningún RoleBinding a la SA `default`, `automountServiceAccountToken: false` salvo que la app hable con la API.

### 5.3 Restringir el acceso a la API

#### Flujo de una petición

`Autenticación → Autorización → Admission (mutating → validación de esquema → validating) → etcd`

#### Flags del kube-apiserver relevantes

```yaml
- --anonymous-auth=false                          # ver advertencia abajo
- --authorization-mode=Node,RBAC
- --enable-admission-plugins=NodeRestriction
- --kubelet-certificate-authority=/etc/kubernetes/pki/ca.crt
- --profiling=false
```

- **NodeRestriction**: el kubelet de un nodo solo puede modificar su propio objeto Node y los pods ligados a él, y no puede tocar etiquetas `node-restriction.kubernetes.io/*`. Tarea clásica: "verifica que un kubelet no puede etiquetar otros nodos".

```bash
# Desde un worker, usando la identidad del kubelet
export KUBECONFIG=/etc/kubernetes/kubelet.conf
kubectl label node controlplane foo=bar              # debe ser Forbidden
kubectl label node $(hostname) node-restriction.kubernetes.io/x=y   # Forbidden
```

- **anonymous-auth**: deshabilitarlo es una petición habitual. Con kubeadm, ten en cuenta que las *probes* del propio apiserver (`/livez`, `/readyz`) se hacen sin credenciales; tras el cambio **vigila que el pod no entre en un bucle de reinicios** (`crictl ps -a`). En versiones recientes existe la alternativa de configurar el acceso anónimo solo a endpoints de salud mediante `AuthenticationConfiguration` (sección `anonymous` con `conditions`); si la tarea lo pide, búscalo en la página "Authenticating".

- **Exposición del Service `kubernetes`**: si el Service `default/kubernetes` es de tipo NodePort, la API queda expuesta en todos los nodos. Debe ser `ClusterIP`. Si el apiserver tiene `--kubernetes-service-node-port`, elimina ese flag y luego:

```bash
k get svc kubernetes
k delete svc kubernetes    # el apiserver lo recrea como ClusterIP
```

#### Usuarios con certificados X.509 (CSR)

```bash
openssl genrsa -out jane.key 2048
openssl req -new -key jane.key -subj "/CN=jane/O=developers" -out jane.csr

cat <<EOF | k apply -f -
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: jane
spec:
  request: $(base64 -w0 < jane.csr)
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400
  usages:
  - client auth
EOF

k certificate approve jane
k get csr jane -o jsonpath='{.status.certificate}' | base64 -d > jane.crt

k config set-credentials jane --client-key=jane.key --client-certificate=jane.crt --embed-certs
k config set-context jane --cluster=kubernetes --user=jane
k --context jane auth whoami
```

`CN` = usuario, `O` = grupos. Nunca uses `O=system:masters` (bypass total de RBAC, no se puede revocar).

### 5.4 Actualizar Kubernetes (kubeadm)

Por qué es seguridad: solo las **tres últimas minor** reciben parches. Reglas de *version skew*: el kubelet puede ir hasta 3 minor por detrás del apiserver, nunca por delante; se sube **de una minor en una minor**.

```bash
# --- Control plane ---
k drain controlplane --ignore-daemonsets
ssh controlplane; sudo -i

# Repo pkgs.k8s.io: es por minor; cambia la versión en el fichero
sed -i 's#v1.34#v1.35#' /etc/apt/sources.list.d/kubernetes.list
apt-get update
apt-cache madison kubeadm | head

apt-mark unhold kubeadm && apt-get install -y kubeadm='1.35.0-*' && apt-mark hold kubeadm
kubeadm upgrade plan
kubeadm upgrade apply v1.35.0

apt-mark unhold kubelet kubectl && apt-get install -y kubelet='1.35.0-*' kubectl='1.35.0-*' && apt-mark hold kubelet kubectl
systemctl daemon-reload && systemctl restart kubelet
exit; exit
k uncordon controlplane

# --- Cada worker ---
k drain node01 --ignore-daemonsets
ssh node01; sudo -i
# (mismo cambio de repo e instalación de kubeadm)
kubeadm upgrade node
# (instalar kubelet/kubectl, restart kubelet)
exit; exit
k uncordon node01
k get nodes
```

> ⚠️ Lee el enunciado: a veces piden subir **solo** el control plane, o a una patch concreta. Haz exactamente eso.

---

## 6. Dominio 3 — System Hardening (10 %)

**Competencias del currículo:**

- Minimizar la huella del sistema operativo del host (reducir superficie de ataque).
- Usar gestión de identidades y accesos con mínimo privilegio.
- Minimizar el acceso externo a la red.
- Usar adecuadamente herramientas de *hardening* del kernel como AppArmor y seccomp.

### 6.1 Reducir la superficie del host

```bash
# Servicios
systemctl list-units --type=service --state=running
systemctl stop vsftpd && systemctl disable vsftpd      # o: systemctl disable --now vsftpd

# Paquetes
apt list --installed | grep -i <nombre>
apt-get purge -y <paquete>

# Puertos en escucha y el proceso responsable
ss -tlnp
ss -ulnp
lsof -i :21

# Binario de un proceso y su paquete
ls -l /proc/<PID>/exe
dpkg -S /usr/sbin/vsftpd

# Módulos del kernel no necesarios
lsmod | grep -E 'sctp|dccp'
cat <<EOF > /etc/modprobe.d/blacklist-cks.conf
blacklist sctp
blacklist dccp
EOF

# Binarios SUID
find / -perm -4000 -type f 2>/dev/null
```

**Tarea típica:** "Un proceso escucha en el puerto 1234 de node01. Localiza el binario, mata el proceso y borra el binario."

```bash
ss -tlnp | grep 1234          # users:(("app",pid=5555,fd=3))
ls -l /proc/5555/exe          # -> /usr/bin/app
kill -9 5555
rm /usr/bin/app
# Si es un servicio systemd, deshabilítalo o volverá a arrancar
systemctl list-units --all | grep -i app
```

### 6.2 Mínimo privilegio en identidades del host

```bash
# Usuarios con shell y con UID 0
grep -vE 'nologin|false' /etc/passwd
awk -F: '$3==0' /etc/passwd

# Grupos privilegiados
getent group sudo docker

# Quitar un usuario de un grupo / bloquear cuenta
gpasswd -d bob docker
usermod -L bob
usermod -s /usr/sbin/nologin bob
userdel -r bob

# Sudoers
visudo
ls /etc/sudoers.d/

# SSH (/etc/ssh/sshd_config)
#   PermitRootLogin no
#   PasswordAuthentication no
systemctl restart ssh
```

> 💡 Pertenecer al grupo `docker` (o tener acceso al socket de containerd) equivale a ser root en el nodo.

En la nube, el "mínimo privilegio" incluye que el **rol de IAM del nodo** tenga lo justo y que los pods usen identidades propias (IRSA / Workload Identity), además de bloquear el endpoint de metadatos (sección 4.4).

### 6.3 Minimizar el acceso externo a la red

Conocer `ufw` a nivel básico:

```bash
ufw status verbose
ufw default deny incoming
ufw allow 22/tcp
ufw allow 6443/tcp
ufw allow from 10.0.0.0/24 to any port 10250 proto tcp
ufw enable
```

> ⚠️ Antes de activar un firewall en un nodo, asegúrate de permitir SSH y los puertos de Kubernetes y del CNI, o te quedarás fuera del nodo en mitad del examen.

### 6.4 AppArmor

#### Fundamentos

- Módulo LSM que restringe a un **programa** (ficheros, red, capabilities) mediante perfiles.
- Modos: `enforce` (bloquea) y `complain` (solo registra).
- Los perfiles se cargan **en el kernel de cada nodo**. Kubernetes no los distribuye: si el pod cae en un nodo sin el perfil, no arranca (`CreateContainerError` / `Blocked`).

```bash
aa-status                                # perfiles cargados y modo
apparmor_parser -q /etc/apparmor.d/k8s-deny-write     # cargar (o recargar con -r)
apparmor_parser -R /etc/apparmor.d/k8s-deny-write     # descargar
aa-complain /etc/apparmor.d/perfil
aa-enforce /etc/apparmor.d/perfil
```

Perfil de ejemplo (deniega escritura en todo el sistema de ficheros):

```apparmor
#include <tunables/global>

profile k8s-deny-write flags=(attach_disconnected) {
  #include <abstractions/base>
  file,
  deny /** w,
}
```

> El **nombre del perfil** es el que va después de `profile`, no el nombre del fichero. Compruébalo con `aa-status | grep k8s`.

#### Aplicarlo a un pod (campo GA desde v1.30)

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: hello-apparmor
spec:
  nodeName: node01                       # donde está cargado el perfil
  securityContext:
    appArmorProfile:                     # a nivel de pod (todos los contenedores)
      type: Localhost
      localhostProfile: k8s-deny-write
  containers:
  - name: hello
    image: busybox:1.36
    command: ["sh", "-c", "sleep 1h"]
    # También puede ir en containers[].securityContext.appArmorProfile
```

Tipos: `RuntimeDefault`, `Localhost`, `Unconfined`. La antigua anotación `container.apparmor.security.beta.kubernetes.io/<container>: localhost/<perfil>` está **obsoleta**; reconócela si aparece en un YAML heredado, pero usa el campo.

**Verificación:**

```bash
k exec hello-apparmor -- cat /proc/1/attr/current     # k8s-deny-write (enforce)
k exec hello-apparmor -- touch /tmp/x                 # Permission denied
```

### 6.5 Seccomp

#### Fundamentos de seccomp

- Filtra **llamadas al sistema** (syscalls) que un proceso puede hacer al kernel.
- `RuntimeDefault`: perfil por defecto del runtime (containerd); bloquea decenas de syscalls peligrosas. Es lo que exige el nivel `restricted` de PSS.
- `Localhost`: perfil JSON propio, **relativo a `/var/lib/kubelet/seccomp/`** en el nodo.
- `Unconfined`: sin filtro (era el valor por defecto histórico).

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: audit-pod
spec:
  securityContext:
    seccompProfile:
      type: Localhost
      localhostProfile: profiles/audit.json     # → /var/lib/kubelet/seccomp/profiles/audit.json
  containers:
  - name: app
    image: nginx:1.27
```

Perfiles de ejemplo:

```json
// /var/lib/kubelet/seccomp/profiles/audit.json — registra todo, no bloquea
{ "defaultAction": "SCMP_ACT_LOG" }
```

```json
// /var/lib/kubelet/seccomp/profiles/deny-list.json — permite todo menos lo listado
{
  "defaultAction": "SCMP_ACT_ALLOW",
  "syscalls": [
    { "names": ["mkdir", "mkdirat", "chmod", "fchmodat"], "action": "SCMP_ACT_ERRNO" }
  ]
}
```

```bash
# Las syscalls registradas con SCMP_ACT_LOG aparecen en:
grep -i syscall /var/log/syslog | tail
journalctl -k | grep -i audit | tail
```

**Seccomp por defecto para todo el nodo** (KubeletConfiguration):

```yaml
seccompDefault: true      # todos los pods sin perfil explícito usan RuntimeDefault
```

> ⚠️ El fichero del perfil `Localhost` debe existir **en el nodo donde se programa el pod**, igual que con AppArmor. Si no, el pod queda en `CreateContainerError`; `k describe pod` te lo dirá.

---

## 7. Dominio 4 — Minimize Microservice Vulnerabilities (20 %)

**Competencias del currículo:**

- Usar los Pod Security Standards adecuados.
- Gestionar los Secrets de Kubernetes.
- Entender e implementar técnicas de aislamiento (multi-tenancy, contenedores sandbox, etc.).
- Implementar cifrado pod-a-pod (Cilium; el currículo también menciona Istio como opción).

### 7.1 SecurityContext: la base de todo

```yaml
apiVersion: v1
kind: Pod
metadata:
  name: hardened
spec:
  securityContext:                 # nivel pod
    runAsNonRoot: true
    runAsUser: 10001
    runAsGroup: 10001
    fsGroup: 10001
    seccompProfile:
      type: RuntimeDefault
  containers:
  - name: app
    image: nginxinc/nginx-unprivileged:1.27
    securityContext:               # nivel contenedor (prevalece sobre el de pod)
      allowPrivilegeEscalation: false
      readOnlyRootFilesystem: true
      privileged: false
      capabilities:
        drop: ["ALL"]
        # add: ["NET_BIND_SERVICE"]   # solo si hace falta
    volumeMounts:
    - name: tmp
      mountPath: /tmp
  volumes:
  - name: tmp
    emptyDir: {}
```

| Campo | Qué evita |
| --- | --- |
| `runAsNonRoot: true` | Que el contenedor arranque como UID 0 (el kubelet lo bloquea) |
| `allowPrivilegeEscalation: false` | Ganar privilegios vía setuid/`no_new_privs` |
| `privileged: false` | Acceso a todos los dispositivos y capabilities del host |
| `capabilities.drop: [ALL]` | Capacidades del kernel no necesarias |
| `readOnlyRootFilesystem: true` | Modificar binarios o soltar herramientas en el contenedor |
| `hostPID/hostIPC/hostNetwork: false` | Ver procesos/red del nodo |

> 💡 Hay campos que solo existen a nivel de contenedor: `allowPrivilegeEscalation`, `privileged`, `capabilities`, `readOnlyRootFilesystem`. Si los pones a nivel de pod, el apiserver los rechaza.

### 7.2 Pod Security Standards y Pod Security Admission (PSA)

Tres niveles:

| Nivel | Resumen |
| --- | --- |
| `privileged` | Sin restricciones |
| `baseline` | Bloquea escaladas conocidas: privileged, hostPath, hostNetwork/PID/IPC, hostPorts, capabilities añadidas fuera de una lista corta, AppArmor/seccomp `Unconfined`... |
| `restricted` | Baseline + `runAsNonRoot: true`, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]` (solo se permite añadir `NET_BIND_SERVICE`), seccomp `RuntimeDefault` o `Localhost`, tipos de volumen limitados |

Tres modos, configurables por namespace mediante etiquetas:

| Modo | Efecto |
| --- | --- |
| `enforce` | Rechaza pods que violan el nivel |
| `audit` | Los admite, pero anota el evento en el audit log |
| `warn` | Los admite, pero devuelve un aviso al cliente |

```bash
k label ns team-a \
  pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/enforce-version=latest \
  pod-security.kubernetes.io/warn=restricted \
  pod-security.kubernetes.io/audit=restricted

# Simular antes de aplicar: ¿qué pods existentes violarían el nivel?
k label --dry-run=server --overwrite ns team-a pod-security.kubernetes.io/enforce=restricted
```

> ⚠️ **Trampa clásica:** PSA evalúa **pods**. Si aplicas `enforce` a un namespace con un Deployment que viola la política, el Deployment se crea sin error, pero el ReplicaSet no consigue crear pods. Míralo con `k -n team-a get events` o `k -n team-a describe rs`. Y los pods que ya existían **no se eliminan**: si la tarea dice "haz que solo corran pods conformes", tienes que borrar/recrear los antiguos.

**Configuración a nivel de clúster** (por defecto y exenciones), vía `--admission-control-config-file`:

```yaml
apiVersion: apiserver.config.k8s.io/v1
kind: AdmissionConfiguration
plugins:
- name: PodSecurity
  configuration:
    apiVersion: pod-security.admission.config.k8s.io/v1
    kind: PodSecurityConfiguration
    defaults:
      enforce: "baseline"
      enforce-version: "latest"
      audit: "restricted"
      audit-version: "latest"
      warn: "restricted"
      warn-version: "latest"
    exemptions:
      usernames: []
      runtimeClasses: []
      namespaces: ["kube-system"]
```

> 💡 **Si vienes de OpenShift:** las SCC (`restricted-v2`, `anyuid`, `privileged`...) cumplen el mismo papel que PSA, pero se asignan a usuarios/SA vía RBAC y además *mutan* el pod (asignan UID del rango del namespace). PSA solo valida y se aplica por namespace. En el examen solo verás PSA.

### 7.3 Políticas de admisión personalizadas

PSA cubre la seguridad del pod. Para reglas propias (registros permitidos, etiquetas obligatorias, prohibir `latest`...) tienes tres herramientas; las dos primeras son las que más aparecen.

#### ValidatingAdmissionPolicy (nativa, CEL, GA desde v1.30)

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicy
metadata:
  name: allowed-registries
spec:
  failurePolicy: Fail
  matchConstraints:
    resourceRules:
    - apiGroups: [""]
      apiVersions: ["v1"]
      operations: ["CREATE", "UPDATE"]
      resources: ["pods"]
  validations:
  - expression: >-
      object.spec.containers.all(c, c.image.startsWith('registry.internal.corp/'))
    message: "Solo se permiten imágenes de registry.internal.corp"
---
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicyBinding
metadata:
  name: allowed-registries-binding
spec:
  policyName: allowed-registries
  validationActions: ["Deny"]
  matchResources:
    namespaceSelector:
      matchLabels:
        env: prod
```

> ⚠️ Una `ValidatingAdmissionPolicy` **no hace nada sin su Binding**.

#### OPA Gatekeeper

Dos piezas: `ConstraintTemplate` (la lógica en Rego, define un nuevo CRD) y `Constraint` (la instancia con parámetros y alcance).

```yaml
apiVersion: templates.gatekeeper.sh/v1
kind: ConstraintTemplate
metadata:
  name: k8sallowedrepos
spec:
  crd:
    spec:
      names:
        kind: K8sAllowedRepos
      validation:
        openAPIV3Schema:
          type: object
          properties:
            repos:
              type: array
              items:
                type: string
  targets:
  - target: admission.k8s.gatekeeper.sh
    rego: |
      package k8sallowedrepos

      violation[{"msg": msg}] {
        container := input.review.object.spec.containers[_]
        not startswith_any(container.image, input.parameters.repos)
        msg := sprintf("imagen <%v> no permitida", [container.image])
      }

      startswith_any(image, repos) {
        startswith(image, repos[_])
      }
---
apiVersion: constraints.gatekeeper.sh/v1beta1
kind: K8sAllowedRepos
metadata:
  name: prod-repos
spec:
  match:
    kinds:
    - apiGroups: [""]
      kinds: ["Pod"]
    namespaces: ["prod"]
  parameters:
    repos:
    - "registry.internal.corp/"
```

```bash
k get constrainttemplates
k get k8sallowedrepos prod-repos -o yaml     # .status.totalViolations y .status.violations (auditoría de recursos existentes)
```

En el examen es más habitual **modificar** una política existente (p. ej., añadir un registro a la lista o corregir el Rego) que escribirla desde cero.

#### Kyverno

Políticas en YAML puro (`ClusterPolicy`). No es foco habitual del CKS, pero el concepto es idéntico y, si ya lo usas en el trabajo, te ayudará a razonar sobre Gatekeeper.

### 7.4 Secrets

#### Lo que tienes que tener claro

- Un Secret está en **base64, no cifrado**. Cualquiera con `get` sobre secrets o acceso a etcd lo lee.
- Montar como **volumen** es preferible a variables de entorno (las env se filtran en logs, `/proc/<pid>/environ`, `crictl inspect`, volcados de error).
- El kubelet guarda los secrets montados en **tmpfs**, no en disco.

```bash
k -n app create secret generic db --from-literal=user=admin --from-literal=pass=S3cr3t
k -n app get secret db -o jsonpath='{.data.pass}' | base64 -d
```

```yaml
spec:
  containers:
  - name: app
    image: nginx:1.27
    volumeMounts:
    - name: db
      mountPath: /etc/db
      readOnly: true
  volumes:
  - name: db
    secret:
      secretName: db
      defaultMode: 0400
```

#### Cómo un atacante extrae secrets (y te lo pueden pedir en el examen)

```bash
# Desde etcd (en el control plane)
ETCDCTL_API=3 etcdctl \
  --endpoints https://127.0.0.1:2379 \
  --cacert /etc/kubernetes/pki/etcd/ca.crt \
  --cert /etc/kubernetes/pki/apiserver-etcd-client.crt \
  --key /etc/kubernetes/pki/apiserver-etcd-client.key \
  get /registry/secrets/app/db | hexdump -C | head -40

# Desde el runtime de un nodo (variables de entorno)
crictl ps | grep app
crictl inspect <id> | jq '.info.config.envs'

# Desde el sistema de ficheros del contenedor
cat /proc/<PID>/root/etc/db/pass
```

#### Cifrado en reposo (encryption at rest) — tarea de alto valor

1. Genera una clave de 32 bytes:

```bash
head -c 32 /dev/urandom | base64
```

1. Crea `/etc/kubernetes/enc/enc.yaml`:

```yaml
apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
- resources:
  - secrets
  providers:
  - aescbc:                 # el PRIMER provider es el que cifra lo nuevo
      keys:
      - name: key1
        secret: <BASE64_DE_32_BYTES>
  - identity: {}            # permite leer lo que aún esté en claro
```

1. Edita el apiserver:

```yaml
    - --encryption-provider-config=/etc/kubernetes/enc/enc.yaml
    volumeMounts:
    - name: enc
      mountPath: /etc/kubernetes/enc
      readOnly: true
  volumes:
  - name: enc
    hostPath:
      path: /etc/kubernetes/enc
      type: DirectoryOrCreate
```

1. **Re-cifra los secrets existentes** (solo los nuevos se cifran automáticamente):

```bash
k get secrets -A -o json | k replace -f -
```

1. Verifica en etcd: el valor debe empezar por `k8s:enc:aescbc:v1:key1:` y no mostrar el texto en claro.

```bash
ETCDCTL_API=3 etcdctl ... get /registry/secrets/app/db | hexdump -C | head
```

**Orden de providers y su significado:**

| Situación | Configuración |
| --- | --- |
| Activar cifrado | `aescbc` (o `aesgcm`/`secretbox`) primero, `identity` después |
| Rotar clave | Añade `key2` **la primera** dentro de `keys`, reinicia apiserver, re-cifra todo, luego elimina `key1` |
| Descifrar (desactivar) | `identity` primero, el provider antiguo después, re-cifra todo (`replace`) y, finalmente, quita el antiguo |

> ⚠️ Si pones `identity` primero, **no se cifra nada**. Es la trampa número uno de este ejercicio.
> 💡 En producción el estándar es `kms` (v2) con un KMS externo; `aescbc` deja la clave en un fichero del control plane. En el examen verás `aescbc`, `aesgcm` o `secretbox`.

**Gestores externos**: External Secrets Operator, Secrets Store CSI Driver con Vault/AWS Secrets Manager. Conceptuales para el examen.

### 7.5 Aislamiento: sandbox, multi-tenancy y user namespaces

#### Contenedores sandbox con RuntimeClass

Un contenedor normal comparte el kernel del host: un *exploit* de kernel = compromiso del nodo. Los runtimes sandbox añaden una barrera:

- **gVisor (`runsc`)**: un kernel en espacio de usuario intercepta las syscalls.
- **Kata Containers**: cada pod en una micro-VM ligera.

containerd debe tener el handler configurado (`/etc/containerd/config.toml`):

```toml
# containerd 1.x (config version 2)
[plugins."io.containerd.grpc.v1.cri".containerd.runtimes.runsc]
  runtime_type = "io.containerd.runsc.v1"

# containerd 2.x (config version 3)
# [plugins.'io.containerd.cri.v1.runtime'.containerd.runtimes.runsc]
#   runtime_type = 'io.containerd.runsc.v1'
```

```bash
systemctl restart containerd
```

```yaml
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata:
  name: gvisor
handler: runsc          # debe coincidir con el nombre en la config de containerd
---
apiVersion: v1
kind: Pod
metadata:
  name: sandboxed
spec:
  runtimeClassName: gvisor
  containers:
  - name: app
    image: nginx:1.27
```

**Verificación:**

```bash
k exec sandboxed -- dmesg          # verás mensajes de arranque de gVisor ("Starting gVisor...")
k exec sandboxed -- uname -r       # versión de kernel "falsa" de gVisor
```

> 💡 Si la tarea dice "todos los pods del Deployment X deben usar gVisor", edita `spec.template.spec.runtimeClassName` del Deployment. Si el nodo donde caen no tiene `runsc`, el pod fallará: revisa si debes añadir `nodeSelector`, o usa `scheduling.nodeSelector` dentro de la propia RuntimeClass.

#### Multi-tenancy (aislamiento lógico)

Capas que se combinan:

1. **Namespace por tenant**.
2. **RBAC** acotado al namespace.
3. **NetworkPolicy** default-deny + permisos explícitos.
4. **PSA** `restricted` (o `baseline` como mínimo).
5. **ResourceQuota y LimitRange** (evitan denegación de servicio entre tenants).
6. **Aislamiento de nodos** para tenants sensibles: taints/tolerations + nodeSelector/affinity, o RuntimeClass sandbox.

#### User namespaces

Con `hostUsers: false`, el UID 0 dentro del contenedor se mapea a un UID sin privilegios en el host. Reduce drásticamente el impacto de un *escape*. Está activado por defecto en versiones recientes (beta desde 1.30 y habilitado por defecto desde 1.33): compruébalo para la versión del examen.

```yaml
spec:
  hostUsers: false
```

### 7.6 Cifrado pod-a-pod

Por defecto, el tráfico entre pods viaja **en claro** dentro de la red del clúster.

#### Opción A — Cilium con cifrado transparente (WireGuard o IPsec)

Cifra el tráfico entre nodos a nivel de red; las aplicaciones no se enteran.

```bash
# Instalación / actualización con la CLI de Cilium
cilium install --set encryption.enabled=true --set encryption.type=wireguard
# o con Helm:
helm upgrade cilium cilium/cilium -n kube-system --reuse-values \
  --set encryption.enabled=true --set encryption.type=wireguard

cilium status | grep -i encryption
cilium encrypt status        # en versiones recientes de la CLI
k -n kube-system exec ds/cilium -- cilium-dbg status | grep -i encryption
```

Para IPsec se necesita además un Secret con la clave (`cilium-ipsec-keys`); la documentación de Cilium tiene el comando exacto.

#### Opción B — Cilium mutual authentication

Autenticación mutua entre identidades de workloads (SPIFFE/SPIRE) declarada en la política:

```yaml
apiVersion: cilium.io/v2
kind: CiliumNetworkPolicy
metadata:
  name: backend-mutual-auth
  namespace: prod
spec:
  endpointSelector:
    matchLabels:
      app: backend
  ingress:
  - fromEndpoints:
    - matchLabels:
        app: frontend
    authentication:
      mode: "required"
```

Requiere que Cilium esté desplegado con `authentication.mutual.spire.enabled=true` (y SPIRE).

#### Opción C — Service mesh (Istio) con mTLS STRICT

```yaml
apiVersion: security.istio.io/v1
kind: PeerAuthentication
metadata:
  name: default
  namespace: prod
spec:
  mtls:
    mode: STRICT
```

Los pods deben tener el sidecar inyectado (`k label ns prod istio-injection=enabled` y reiniciar) o usar el modo ambient.

> 💡 Diferencia conceptual que te pueden preguntar indirectamente: WireGuard/IPsec cifran **nodo a nodo** (capa de red), mTLS cifra y además **autentica identidades de servicio** (capa de aplicación/transporte).

---

## 8. Dominio 5 — Supply Chain Security (20 %)

**Competencias del currículo:**

- Minimizar la huella de las imágenes base.
- Entender tu cadena de suministro (SBOM, CI/CD, repositorios de artefactos).
- Asegurar la cadena de suministro (registros permitidos, firmar y validar artefactos, etc.).
- Realizar análisis estático de workloads e imágenes (Kubesec, KubeLinter, etc.).

### 8.1 Minimizar la huella de las imágenes

Principios:

1. **Base mínima**: `distroless`, `scratch` (binarios estáticos), `alpine` o imágenes *slim*. Menos paquetes = menos CVE y menos herramientas para un atacante.
2. **Multi-stage build**: compila en una imagen con toolchain, copia solo el artefacto a la imagen final.
3. **Versiones fijadas**: nunca `latest`; mejor aún, por **digest** (`@sha256:...`).
4. **Usuario no root** con `USER`.
5. **Sin secretos** en capas (`ENV PASSWORD=...`, `COPY .env`): aunque los borres en una capa posterior, siguen en la anterior.
6. **Menos capas y limpieza** en la misma instrucción `RUN`.

**Dockerfile malo → bueno** (ejercicio típico: "corrige el Dockerfile según buenas prácticas"):

```dockerfile
# ❌ Antes
FROM ubuntu:latest
RUN apt-get update
RUN apt-get install -y golang curl vim
ENV API_TOKEN=abc123
COPY . /src
WORKDIR /src
RUN go build -o /app
USER root
CMD ["/app"]
```

```dockerfile
# ✅ Después
FROM golang:1.23 AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 go build -o /app

FROM gcr.io/distroless/static-debian12:nonroot
COPY --from=build /app /app
USER 65532:65532
ENTRYPOINT ["/app"]
```

> 💡 Cuando la tarea dice "cambia solo dos líneas", haz **solo** eso. Lo típico: fijar la versión de la imagen base y cambiar `USER root` por un usuario sin privilegios.

### 8.2 Entender la cadena de suministro y SBOM

**SBOM** (*Software Bill of Materials*): inventario de componentes y versiones de un artefacto. Formatos estándar: **SPDX** (Linux Foundation) y **CycloneDX** (OWASP).

```bash
# Trivy genera SBOM
trivy image --format cyclonedx --output sbom.cdx.json nginx:1.27
trivy image --format spdx-json --output sbom.spdx.json nginx:1.27

# Escanear vulnerabilidades a partir de un SBOM
trivy sbom sbom.cdx.json

# bom (kubernetes-sigs) — SPDX
bom generate --image registry.k8s.io/kube-apiserver:v1.35.0 --format json --output apiserver.spdx.json
bom document outline apiserver.spdx.json

# syft (alternativa)
syft nginx:1.27 -o spdx-json > sbom.json
```

**Tarea tipo:** "genera el SBOM en formato SPDX-JSON de la imagen X y guárdalo en /opt/...". Lee con atención el formato pedido (`spdx` en tag-value vs `spdx-json`, `cyclonedx`) y la ruta exacta.

**Visión de pipeline (conceptual):** código → build en CI (runners efímeros, sin credenciales de larga duración) → escaneo (SAST, dependencias, imagen) → SBOM → firma → push a registro privado → admisión en el clúster que solo acepta imágenes firmadas/de registros permitidos → escaneo continuo en runtime. Marco de referencia: **SLSA** (niveles de garantía sobre la procedencia del build).

### 8.3 Asegurar la cadena de suministro

#### Registros permitidos

Con ValidatingAdmissionPolicy o Gatekeeper (sección 7.3), o con un webhook propio. Y fija imágenes por digest:

```bash
crictl inspecti nginx:1.27 | jq -r '.status.repoDigests[]'
# image: nginx@sha256:...
```

#### ImagePolicyWebhook (admission controller nativo)

Envía cada imagen a un servicio externo que decide si se admite. Tarea muy típica: "configura el ImagePolicyWebhook; el backend está en https://... ; si el backend no responde, se debe **denegar**".

1. Fichero de configuración del plugin `/etc/kubernetes/admission/admission-config.yaml`:

```yaml
apiVersion: apiserver.config.k8s.io/v1
kind: AdmissionConfiguration
plugins:
- name: ImagePolicyWebhook
  configuration:
    imagePolicy:
      kubeConfigFile: /etc/kubernetes/admission/imagepolicy-kubeconfig.yaml
      allowTTL: 50
      denyTTL: 50
      retryBackoff: 500
      defaultAllow: false        # fail-closed: si el backend no responde, se deniega
```

1. kubeconfig del backend `/etc/kubernetes/admission/imagepolicy-kubeconfig.yaml` (`clusters` = el webhook, `users` = credenciales del apiserver hacia él):

```yaml
apiVersion: v1
kind: Config
clusters:
- name: image-checker
  cluster:
    certificate-authority: /etc/kubernetes/admission/webhook-ca.crt
    server: https://image-checker.example.com:8443/image_policy
contexts:
- name: default
  context:
    cluster: image-checker
    user: api-server
current-context: default
users:
- name: api-server
  user:
    client-certificate: /etc/kubernetes/admission/apiserver-client.crt
    client-key: /etc/kubernetes/admission/apiserver-client.key
```

1. apiserver:

```yaml
    - --enable-admission-plugins=NodeRestriction,ImagePolicyWebhook
    - --admission-control-config-file=/etc/kubernetes/admission/admission-config.yaml
    volumeMounts:
    - name: admission
      mountPath: /etc/kubernetes/admission
      readOnly: true
  volumes:
  - name: admission
    hostPath:
      path: /etc/kubernetes/admission
      type: DirectoryOrCreate
```

1. Verifica: `k run test --image=nginx` debe fallar con un mensaje del webhook (o por *fail-closed* si el backend no existe).

> ⚠️ Errores habituales: rutas del kubeconfig que no existen **dentro del contenedor** (todas las rutas deben estar bajo un directorio montado); olvidar añadir el plugin a `--enable-admission-plugins` (no basta con el fichero de config); y que un solo `--admission-control-config-file` contiene **todos** los plugins configurados (si ya existe uno para PodSecurity, añade el plugin a ese mismo fichero).

#### Firma y verificación de imágenes (cosign / Sigstore)

```bash
cosign generate-key-pair
cosign sign --key cosign.key registry.example.com/app@sha256:<digest>
cosign verify --key cosign.pub registry.example.com/app@sha256:<digest>
```

En el clúster, la verificación se impone con un admission controller (Kyverno `verifyImages`, Sigstore policy-controller, Connaisseur o Ratify con Gatekeeper). Para el examen basta con dominar el concepto y los comandos básicos.

### 8.4 Análisis estático

#### Trivy (imágenes, ficheros, configuración)

```bash
trivy image nginx:1.19
trivy image --severity HIGH,CRITICAL nginx:1.19
trivy image --severity CRITICAL --ignore-unfixed -q nginx:1.19
trivy image --format json nginx:1.19 | jq '.Results[].Vulnerabilities | length'

trivy fs /ruta/proyecto               # dependencias y secretos en un directorio
trivy config /ruta/manifests          # malas configuraciones en YAML/Dockerfile/Terraform
trivy k8s --report summary            # clúster en vivo (puede tardar)
```

**Tarea tipo:** "en el namespace X hay varios pods; elimina (o escala a 0) los que usen imágenes con vulnerabilidades CRITICAL".

```bash
k -n x get pods -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[*].image
for img in $(k -n x get pods -o jsonpath='{.items[*].spec.containers[*].image}' | tr ' ' '\n' | sort -u); do
  echo "== $img"; trivy image -q --severity CRITICAL "$img" | grep -E "Total:"
done
```

> 💡 Trivy puede tardar en descargar su base de datos la primera vez. En el examen suele estar precargada; si no, `--skip-db-update` cuando ya la tengas.

#### Kubesec

Puntúa manifiestos según buenas prácticas de seguridad.

```bash
kubesec scan pod.yaml
# Sin binario:
docker run -i kubesec/kubesec:v2 scan /dev/stdin < pod.yaml
```

Salida JSON con `score`, `scoring.critical` (lo que resta) y `scoring.advise` (lo que suma: `readOnlyRootFilesystem`, `runAsNonRoot`, `capabilities.drop`, `resources.limits`, `serviceAccountName`...). **Tarea tipo:** "modifica el pod hasta que kubesec dé una puntuación de al menos N" o "hasta que no haya críticos".

#### KubeLinter

```bash
kube-linter lint pod.yaml
kube-linter lint ./manifests/
kube-linter checks list
```

Reporta, por ejemplo: `run-as-non-root`, `no-read-only-root-fs`, `unset-cpu-requirements`, `latest-tag`, `privileged-container`. Cada hallazgo indica el objeto, el problema y la remediación.

#### Revisión manual de manifiestos

Muchas tareas son simplemente "aquí hay N ficheros YAML/Dockerfile, indica cuáles tienen problemas de seguridad" o "corrígelos". Lista de comprobación mental:

`privileged`, `hostPath`, `hostNetwork/hostPID/hostIPC`, `runAsUser: 0`, `allowPrivilegeEscalation: true`, `capabilities.add` (SYS_ADMIN, NET_ADMIN...), sin `readOnlyRootFilesystem`, imágenes `latest`, secretos en `env` en claro, `automountServiceAccountToken` innecesario.

---

## 9. Dominio 6 — Monitoring, Logging and Runtime Security (20 %)

**Competencias del currículo:**

- Realizar analítica de comportamiento para detectar actividades maliciosas.
- Detectar amenazas en la infraestructura física, aplicaciones, redes, datos, usuarios y workloads.
- Investigar e identificar fases de un ataque y actores maliciosos en el entorno.
- Garantizar la inmutabilidad de los contenedores en tiempo de ejecución.
- Usar los audit logs de Kubernetes para monitorizar el acceso.

### 9.1 Falco

#### Arquitectura

Falco captura syscalls con eBPF (driver *modern eBPF* por defecto en versiones recientes) o un módulo de kernel, las enriquece con metadatos de contenedor/Kubernetes y las evalúa contra **reglas**.

En el examen suele estar instalado **como servicio systemd en un nodo**:

```bash
systemctl list-units | grep -i falco        # falco-modern-bpf.service, falco-kmod.service...
systemctl status falco-modern-bpf
journalctl -u falco-modern-bpf -f            # o el nombre de la unidad que aparezca
ls /etc/falco/
#   falco.yaml               ← configuración principal (outputs, rutas de reglas)
#   falco_rules.yaml         ← reglas por defecto (NO editar)
#   falco_rules.local.yaml   ← tus personalizaciones
#   rules.d/                 ← más reglas personalizadas
```

> ⚠️ Edita `falco_rules.local.yaml` (o un fichero en `rules.d/`), **no** `falco_rules.yaml`: este se sobrescribe en actualizaciones y los cambios ahí pueden no ser lo que te pidan.

#### Anatomía de una regla

```yaml
- list: shell_binaries
  items: [bash, sh, zsh, dash, ash]

- macro: container
  condition: (container.id != host)

- rule: Shell in container (CKS)
  desc: Detecta una shell lanzada en un contenedor
  condition: >
    evt.type in (execve, execveat) and evt.dir = < and
    container and proc.name in (shell_binaries)
  output: >
    Shell en contenedor (user=%user.name container_id=%container.id
    container_name=%container.name image=%container.image.repository
    proc=%proc.cmdline parent=%proc.pname)
  priority: WARNING
  tags: [container, shell, cks]
```

Campos que más se usan en `output`: `%evt.time`, `%user.name`, `%user.uid`, `%proc.name`, `%proc.cmdline`, `%proc.pname`, `%container.id`, `%container.name`, `%container.image.repository`, `%k8s.ns.name`, `%k8s.pod.name`, `%fd.name`.

#### Tareas típicas

**1. Cambiar el formato de salida de una regla existente.** Copia la regla a `falco_rules.local.yaml` con el **mismo nombre** y cambia el `output`; o usa `override` (sintaxis actual):

```yaml
- rule: Terminal shell in container
  output: "%evt.time,%container.id,%container.name,%user.name"
  override:
    output: replace
```

**2. Enviar las alertas a un fichero** (`/etc/falco/falco.yaml`):

```yaml
file_output:
  enabled: true
  keep_alive: false
  filename: /var/log/falco-alerts.log
```

**3. Ejecutar Falco manualmente durante un tiempo y quedarte con la salida** (si te piden "recoge los eventos durante 30 s"):

```bash
systemctl stop falco-modern-bpf
timeout 30 falco -U | tee /tmp/falco.out       # -U: salida sin buffer
# (opciones de reglas: -r /etc/falco/falco_rules.yaml -r /etc/falco/falco_rules.local.yaml)
systemctl start falco-modern-bpf
```

**4. Identificar el pod que dispara una alerta y neutralizarlo:**

```bash
grep -i "shell" /var/log/syslog | tail       # o journalctl -u falco-...
# Toma el container id de la alerta:
crictl ps -id <container_id>
crictl inspect <container_id> | jq -r '.status.labels["io.kubernetes.pod.name"], .status.labels["io.kubernetes.pod.namespace"]'
# Escalar a 0 el Deployment propietario (no basta con borrar el pod: el ReplicaSet lo recrea)
k -n <ns> get pod <pod> -o jsonpath='{.metadata.ownerReferences[0].name}'
k -n <ns> scale deploy <deploy> --replicas=0
```

> 💡 Valida la sintaxis tras editar reglas: `falco --dry-run` (o mira el `journalctl` justo después de reiniciar el servicio: un error de YAML impide arrancar Falco).

### 9.2 Analítica de comportamiento e investigación de ataques

#### Marcos de referencia

- **MITRE ATT&CK for Containers** y la **Threat Matrix for Kubernetes** (Microsoft). Fases: acceso inicial (imagen comprometida, kubeconfig filtrado, app vulnerable), ejecución (`exec`, nuevo contenedor), persistencia (backdoor en imagen, CronJob, hostPath), escalada de privilegios (pod privilegiado, montar `/`), evasión (borrar logs, renombrar procesos), acceso a credenciales (tokens de SA, secrets, metadatos de la nube), descubrimiento (consultar la API), movimiento lateral, impacto (cryptominería, destrucción de datos).

Para el examen, lo importante es saber **pasar de una alerta a un objeto de Kubernetes** y **de un proceso a un contenedor**:

```bash
# Proceso sospechoso en un nodo → contenedor → pod
ps aux --sort=-%cpu | head
cat /proc/<PID>/cgroup                 # contiene el ID del contenedor
crictl ps | grep <prefijo-id>
crictl inspect <id> | jq '.status.labels'

# Pod → procesos dentro
crictl ps --name <container>
crictl inspect <id> | jq .info.pid
ls -l /proc/<pid>/exe ; cat /proc/<pid>/cmdline | tr '\0' ' '
ls -la /proc/<pid>/root/tmp            # sistema de ficheros del contenedor

# Qué syscalls hace un proceso
strace -f -p <PID> 2>&1 | head -50
# Qué ficheros/sockets abre
lsof -p <PID>
```

**Tarea tipo:** "Un pod del namespace X abre `/dev/mem` (o escribe en `/etc/passwd`, o se conecta a un puerto concreto). Encuéntralo y escala su Deployment a 0." Con Falco ya activo, mira sus alertas; si no, usa `strace`/`/proc` sobre los procesos de los contenedores de ese namespace.

> 💡 Otras herramientas del ecosistema de runtime: **Tracee** (Aqua, eBPF), **Tetragon** (Cilium, eBPF con capacidad de *enforcement*). No son las más habituales en el examen, pero el concepto es el mismo que Falco.

### 9.3 Inmutabilidad de contenedores en runtime

Un contenedor inmutable no puede modificar su propio sistema de ficheros ni instalar herramientas. Técnicas:

1. `readOnlyRootFilesystem: true` + `emptyDir` solo en las rutas que la app necesita escribir (`/tmp`, `/var/cache/nginx`, `/var/run`).
2. Sin privilegios (`privileged: false`, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]`).
3. Imágenes sin shell ni gestor de paquetes (distroless).
4. No ejecutar como root.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: immutable-nginx
  namespace: web
spec:
  replicas: 1
  selector:
    matchLabels: { app: immutable-nginx }
  template:
    metadata:
      labels: { app: immutable-nginx }
    spec:
      containers:
      - name: nginx
        image: nginx:1.27
        securityContext:
          readOnlyRootFilesystem: true
          allowPrivilegeEscalation: false
        volumeMounts:
        - { name: cache, mountPath: /var/cache/nginx }
        - { name: run,   mountPath: /var/run }
        - { name: tmp,   mountPath: /tmp }
      volumes:
      - { name: cache, emptyDir: {} }
      - { name: run,   emptyDir: {} }
      - { name: tmp,   emptyDir: {} }
```

```bash
k -n web exec deploy/immutable-nginx -- touch /etc/test     # Read-only file system
```

**Tarea tipo:** "identifica qué pods de un namespace NO son inmutables y elimínalos". Candidatos: `privileged: true`, sin `readOnlyRootFilesystem`, o con volúmenes que permiten escribir en el host.

```bash
k -n x get pods -o json | jq -r '.items[] |
  [.metadata.name,
   ([.spec.containers[].securityContext.readOnlyRootFilesystem] | tostring),
   ([.spec.containers[].securityContext.privileged] | tostring)] | @tsv'
```

> 💡 Truco que aparece en simuladores: si no puedes cambiar la imagen pero quieres impedir que se use una shell, una `startupProbe` que ejecute `rm` sobre los binarios de shell la deja inutilizable tras el arranque. Es un parche, no una buena práctica, pero ilustra la idea.

### 9.4 Audit logs

#### Conceptos

Cada petición al apiserver pasa por **etapas** y se registra según **niveles**:

| Etapa | Cuándo |
| --- | --- |
| `RequestReceived` | Al recibirla, antes de procesarla |
| `ResponseStarted` | Cabeceras enviadas (solo peticiones largas, p. ej. `watch`) |
| `ResponseComplete` | Respuesta completa |
| `Panic` | Error interno |

| Nivel | Qué registra |
| --- | --- |
| `None` | Nada |
| `Metadata` | Usuario, verbo, recurso, timestamp, código de respuesta… sin cuerpos |
| `Request` | Metadata + cuerpo de la petición |
| `RequestResponse` | Metadata + cuerpo de petición y respuesta |

> ⚠️ **Las reglas se evalúan en orden y gana la PRIMERA que coincide.** Pon las específicas arriba y la regla genérica (catch-all) al final.

#### Política de ejemplo (enunciado típico)

"Registra en `RequestResponse` los cambios en Secrets; en `Metadata` los accesos a Secrets y ConfigMaps; nada de los eventos `get/watch/list` de nodos; en `Request` lo que haga el usuario `system:kube-proxy` sobre endpoints; el resto en `Metadata`".

```yaml
apiVersion: audit.k8s.io/v1
kind: Policy
omitStages:
- "RequestReceived"
rules:
# 1. Cambios en Secrets con cuerpo completo
- level: RequestResponse
  verbs: ["create", "update", "patch", "delete"]
  resources:
  - group: ""
    resources: ["secrets"]

# 2. Cualquier otro acceso a Secrets/ConfigMaps solo metadata (nunca cuerpos de Secrets en lecturas)
- level: Metadata
  resources:
  - group: ""
    resources: ["secrets", "configmaps"]

# 3. Ignorar lecturas de nodos
- level: None
  verbs: ["get", "watch", "list"]
  resources:
  - group: ""
    resources: ["nodes"]

# 4. Usuario concreto
- level: Request
  users: ["system:kube-proxy"]
  resources:
  - group: ""
    resources: ["endpoints", "services"]
  - group: "discovery.k8s.io"
    resources: ["endpointslices"]

# 5. Catch-all
- level: Metadata
```

Selectores disponibles en una regla: `users`, `userGroups`, `verbs`, `resources` (con `group`, `resources`, `resourceNames`), `namespaces`, `nonResourceURLs`, `omitStages`.

#### Activación en el apiserver

```yaml
    - --audit-policy-file=/etc/kubernetes/audit/policy.yaml
    - --audit-log-path=/var/log/kubernetes/audit/audit.log
    - --audit-log-maxage=30         # días
    - --audit-log-maxbackup=5       # nº de ficheros rotados
    - --audit-log-maxsize=100       # MB por fichero
```

Y los volúmenes del patrón de la sección 3.3 (directorio de la política **readOnly**, directorio de logs **escribible**).

> ⚠️ Si `--audit-log-path` apunta a una ruta no montada, el apiserver escribe *dentro del contenedor* (o no arranca): monta el directorio.

#### Analizar el log

```bash
tail -f /var/log/kubernetes/audit/audit.log | jq .

# ¿Quién borró el secret "db"?
jq -c 'select(.objectRef.resource=="secrets" and .objectRef.name=="db" and .verb=="delete")
       | {user: .user.username, ts: .requestReceivedTimestamp, ns: .objectRef.namespace}' \
   /var/log/kubernetes/audit/audit.log

# Acciones de una ServiceAccount concreta
jq -c 'select(.user.username=="system:serviceaccount:dev:ci-bot")
       | [.verb, .objectRef.resource, .objectRef.name, .responseStatus.code]' audit.log

# Peticiones denegadas
jq -c 'select(.responseStatus.code==403) | [.user.username, .verb, .requestURI]' audit.log
```

Tras cambiar la política, **reinicia el apiserver** (moviendo el manifest fuera y dentro, o con un cambio trivial) si no se recarga: el apiserver lee la política al arrancar. Genera actividad de prueba (`k create secret ...`) y comprueba que aparece con el nivel esperado.

**Tarea tipo de investigación:** "Un usuario/SA ha leído secrets que no debía. Usa los audit logs para identificarlo y elimina el permiso". → `jq` sobre el log → `k auth can-i --list --as ...` → localizar binding → corregir RBAC.

---

## 10. Ejercicios integrados tipo examen (con solución)

Hazlos en tu laboratorio **con cronómetro**. Objetivo: cada uno en 6–8 minutos. Intenta resolverlos antes de mirar la solución.

### Ejercicio 1 — Secret cifrado y verificado (≈ 7 %)

> En `cluster1`, habilita el cifrado en reposo de Secrets con `aesgcm` usando la clave que hay en `/opt/key.txt`. Todos los Secrets existentes del namespace `finance` deben quedar cifrados.

<!-- markdownlint-disable MD033 -->
<details>
<summary>Solución</summary>

```bash
ssh cluster1-controlplane1; sudo -i
mkdir -p /etc/kubernetes/enc
cat > /etc/kubernetes/enc/enc.yaml <<EOF
apiVersion: apiserver.config.k8s.io/v1
kind: EncryptionConfiguration
resources:
- resources: ["secrets"]
  providers:
  - aesgcm:
      keys:
      - name: key1
        secret: $(cat /opt/key.txt)
  - identity: {}
EOF
cp /etc/kubernetes/manifests/kube-apiserver.yaml ~/apiserver.bak
vim /etc/kubernetes/manifests/kube-apiserver.yaml
#  + --encryption-provider-config=/etc/kubernetes/enc/enc.yaml
#  + volumeMount /etc/kubernetes/enc (readOnly) + volume hostPath
watch crictl ps   # esperar al nuevo apiserver
kubectl -n finance get secrets -o json | kubectl replace -f -
ETCDCTL_API=3 etcdctl --endpoints https://127.0.0.1:2379 \
  --cacert /etc/kubernetes/pki/etcd/ca.crt \
  --cert /etc/kubernetes/pki/apiserver-etcd-client.crt \
  --key /etc/kubernetes/pki/apiserver-etcd-client.key \
  get /registry/secrets/finance/<nombre> | hexdump -C | head   # k8s:enc:aesgcm:v1:key1
```

Comprueba que la clave en `/opt/key.txt` sea base64 de 16, 24 o 32 bytes (`base64 -d /opt/key.txt | wc -c`).
</details>

### Ejercicio 2 — ServiceAccount con mínimo privilegio (≈ 4 %)

> Crea la SA `reporter` en `monitoring`, sin automontaje de token. Debe poder hacer `get`/`list` de pods en `monitoring` y nada más. Despliega el pod `reporter` (imagen `busybox:1.36`, `sleep 1d`) con esa SA y con el token montado explícitamente.

<details>
<summary>Solución</summary>

```bash
k -n monitoring create sa reporter
k -n monitoring patch sa reporter -p '{"automountServiceAccountToken": false}'
k -n monitoring create role reporter --verb=get,list --resource=pods
k -n monitoring create rolebinding reporter --role=reporter --serviceaccount=monitoring:reporter
k -n monitoring run reporter --image=busybox:1.36 $do -- sleep 1d > reporter.yaml
# editar: spec.serviceAccountName: reporter ; spec.automountServiceAccountToken: true
k apply -f reporter.yaml
k auth can-i list pods -n monitoring --as system:serviceaccount:monitoring:reporter     # yes
k auth can-i list secrets -n monitoring --as system:serviceaccount:monitoring:reporter  # no
k auth can-i list pods -n default --as system:serviceaccount:monitoring:reporter        # no
```

</details>

### Ejercicio 3 — AppArmor en un Deployment (≈ 5 %)

> En `node01` existe `/opt/apparmor/web-deny`. Cárgalo en enforce y aplícalo al contenedor `web` del Deployment `shop/web`, programado solo en `node01`.

<details>
<summary>Solución</summary>

```bash
ssh node01; sudo -i
apparmor_parser -q /opt/apparmor/web-deny
aa-status | grep -i web      # anota el NOMBRE real del perfil, p. ej. "web-deny-write"
exit; exit
k -n shop edit deploy web
```

```yaml
    spec:
      nodeSelector:
        kubernetes.io/hostname: node01
      containers:
      - name: web
        securityContext:
          appArmorProfile:
            type: Localhost
            localhostProfile: web-deny-write
```

```bash
k -n shop rollout status deploy web
k -n shop exec deploy/web -- cat /proc/1/attr/current
```

</details>

### Ejercicio 4 — Audit policy (≈ 7 %)

> Habilita el auditing en `cluster2`: logs en `/var/log/kubernetes/audit.log`, 7 días, 2 backups. Registra a nivel `RequestResponse` los cambios en Deployments del namespace `prod`, a `Metadata` todo lo relativo a Secrets y nada más.

<details>
<summary>Solución</summary>

```yaml
# /etc/kubernetes/audit/policy.yaml
apiVersion: audit.k8s.io/v1
kind: Policy
omitStages: ["RequestReceived"]
rules:
- level: RequestResponse
  namespaces: ["prod"]
  verbs: ["create", "update", "patch", "delete"]
  resources:
  - group: "apps"
    resources: ["deployments"]
- level: Metadata
  resources:
  - group: ""
    resources: ["secrets"]
- level: None
```

Flags: `--audit-policy-file=/etc/kubernetes/audit/policy.yaml`, `--audit-log-path=/var/log/kubernetes/audit.log`, `--audit-log-maxage=7`, `--audit-log-maxbackup=2`. Montajes: directorio `/etc/kubernetes/audit` (readOnly) y `/var/log/kubernetes` (escribible). Verifica creando un Deployment en `prod` y buscándolo con `jq`.

Fíjate en el grupo: Deployments están en `apps`, no en `""`.
</details>

### Ejercicio 5 — PSA y corrección de workloads (≈ 6 %)

> Aplica `enforce=baseline` y `warn=restricted` al namespace `team-blue`. El Deployment `legacy` deja de tener pods: corrígelo para que cumpla `baseline` sin cambiar la imagen.

<details>
<summary>Solución</summary>

```bash
k label ns team-blue pod-security.kubernetes.io/enforce=baseline pod-security.kubernetes.io/warn=restricted
k -n team-blue rollout restart deploy legacy
k -n team-blue get events --sort-by=.lastTimestamp | tail   # te dice qué viola: p. ej. privileged / hostPath
k -n team-blue edit deploy legacy                          # quita privileged: true, hostPath, hostNetwork...
k -n team-blue get pods
```

</details>

### Ejercicio 6 — Falco y respuesta (≈ 6 %)

> En `node02` corre Falco. Un pod del namespace `apps` está leyendo `/etc/shadow`. Configura Falco para registrar, en `/opt/falco/incident.log`, eventos con el formato `tiempo,usuario,nombre-contenedor` durante 40 s, identifica el pod y escala su Deployment a 0.

<details>
<summary>Solución</summary>

```bash
ssh node02; sudo -i
grep -n "Read sensitive file untrusted" -A 25 /etc/falco/falco_rules.yaml   # localiza la regla
cat >> /etc/falco/falco_rules.local.yaml <<'EOF'
- rule: Read sensitive file untrusted
  output: "%evt.time,%user.name,%container.name"
  override:
    output: replace
EOF
systemctl stop falco-modern-bpf          # el nombre de unidad que tenga el nodo
mkdir -p /opt/falco
timeout 40 falco -U | grep -v "^Falco\|^$" > /opt/falco/incident.log
systemctl start falco-modern-bpf
cat /opt/falco/incident.log
crictl ps --name <container-name>
crictl inspect <id> | jq -r '.status.labels["io.kubernetes.pod.name"]'
exit; exit
k -n apps get pod <pod> -o jsonpath='{.metadata.ownerReferences[0].name}'   # ReplicaSet → Deployment
k -n apps scale deploy <deploy> --replicas=0
```

Si la regla existente no existe con ese nombre en tu versión de Falco, escribe una propia con `condition: open_read and container and fd.name=/etc/shadow`.
</details>

### Ejercicio 7 — Escaneo de imágenes (≈ 4 %)

> En el namespace `scan` hay pods con imágenes `nginx:1.19`, `httpd:2.4.39-alpine`, `redis:7.2`. Elimina los pods cuyas imágenes tengan vulnerabilidades CRITICAL.

<details>
<summary>Solución</summary>

```bash
for i in nginx:1.19 httpd:2.4.39-alpine redis:7.2; do
  echo "== $i"; trivy image -q --severity CRITICAL $i | grep Total
done
k -n scan get pods -o custom-columns=N:.metadata.name,I:.spec.containers[*].image
k -n scan delete pod <los-afectados>
```

</details>

### Ejercicio 8 — Mezcla de hardening (≈ 6 %)

> En `cluster3`: (a) el kubelet de `node01` permite acceso anónimo y tiene el read-only port abierto; corrígelo. (b) Asegura que el kube-apiserver use `NodeRestriction`. (c) Haz que `kube-bench` pase el control 1.3.2 (`profiling` del controller-manager).

<details>
<summary>Solución</summary>

```bash
ssh cluster3-node01; sudo -i
vim /var/lib/kubelet/config.yaml   # authentication.anonymous.enabled: false; authorization.mode: Webhook; readOnlyPort: 0
systemctl restart kubelet; systemctl status kubelet
exit; exit
ssh cluster3-controlplane1; sudo -i
grep admission /etc/kubernetes/manifests/kube-apiserver.yaml   # añade NodeRestriction si falta
vim /etc/kubernetes/manifests/kube-controller-manager.yaml     # --profiling=false
kube-bench run --targets master --check 1.3.2
```

</details>

### Ejercicio 9 — RuntimeClass (≈ 4 %)

> Crea una RuntimeClass `untrusted` con handler `runsc`. Haz que todos los pods del Deployment `sandbox/untrusted-app` la usen. Guarda la salida de `dmesg` de uno de ellos en `/opt/gvisor-dmesg.txt` (en el host base).

<details>
<summary>Solución</summary>

```bash
cat <<EOF | k apply -f -
apiVersion: node.k8s.io/v1
kind: RuntimeClass
metadata:
  name: untrusted
handler: runsc
EOF
k -n sandbox patch deploy untrusted-app -p '{"spec":{"template":{"spec":{"runtimeClassName":"untrusted"}}}}'
k -n sandbox rollout status deploy untrusted-app
k -n sandbox exec deploy/untrusted-app -- dmesg > /opt/gvisor-dmesg.txt
```

</details>

### Ejercicio 10 — Registros permitidos con VAP (≈ 5 %)

> En el namespace `restricted`, solo deben admitirse pods con imágenes de `docker.io/library/` o `registry.k8s.io/`. Usa una ValidatingAdmissionPolicy.

<details>
<summary>Solución</summary>

```yaml
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicy
metadata:
  name: trusted-registries
spec:
  failurePolicy: Fail
  matchConstraints:
    resourceRules:
    - apiGroups: [""]
      apiVersions: ["v1"]
      operations: ["CREATE", "UPDATE"]
      resources: ["pods"]
  validations:
  - expression: >-
      object.spec.containers.all(c,
        c.image.startsWith('docker.io/library/') || c.image.startsWith('registry.k8s.io/'))
    message: "Registro no permitido"
---
apiVersion: admissionregistration.k8s.io/v1
kind: ValidatingAdmissionPolicyBinding
metadata:
  name: trusted-registries
spec:
  policyName: trusted-registries
  validationActions: ["Deny"]
  matchResources:
    namespaceSelector:
      matchLabels:
        kubernetes.io/metadata.name: restricted
```

```bash
k -n restricted run ok --image=docker.io/library/nginx:1.27    # admitido
k -n restricted run ko --image=nginx:1.27                       # denegado: el nombre corto no lleva prefijo
```

Ojo: `nginx:1.27` no empieza por `docker.io/library/` aunque se resuelva ahí. La CEL compara texto, no la imagen resuelta. Para cubrir también `initContainers`, añade una expresión equivalente con `object.spec.?initContainers.orValue([])`.
</details>

<!-- markdownlint-enable MD033 -->

---

## 11. Plan de estudio de 8 semanas

Supone ~1–1,5 h diarias entre semana y una sesión larga el fin de semana, y que ya tienes el CKA aprobado (es requisito para presentarte).

| Semana | Contenido | Entregable |
| --- | --- | --- |
| 1 | Montar laboratorio kubeadm (2 clústeres, uno con Cilium). Sección 3 hasta romper y recuperar el apiserver 10 veces | Capaz de recuperar un apiserver caído en < 3 min |
| 2 | Dominio 1: NetworkPolicy (20 políticas distintas), kube-bench, Ingress TLS, binarios | Default-deny + DNS + metadata block de memoria |
| 3 | Dominio 2: RBAC, SA, CSR, NodeRestriction, upgrade completo con kubeadm | Upgrade de control plane + worker en < 15 min |
| 4 | Dominio 3: AppArmor, seccomp, superficie del SO | Aplicar perfil AppArmor y seccomp a un Deployment sin mirar |
| 5 | Dominio 4: SecurityContext, PSA, VAP/Gatekeeper, cifrado de Secrets, gVisor, cifrado Cilium | Cifrado en reposo completo en < 8 min |
| 6 | Dominio 5: Dockerfiles, Trivy, SBOM, Kubesec, KubeLinter, ImagePolicyWebhook | ImagePolicyWebhook funcionando *fail-closed* |
| 7 | Dominio 6: Falco, investigación con crictl//proc, inmutabilidad, audit logs | Audit policy de 5 reglas en < 8 min |
| 8 | **killer.sh sesión 1** (lunes) → repasar todo lo fallado → Killercoda diario → **killer.sh sesión 2** (viernes) → examen la semana siguiente | > 70 % en la segunda sesión de killer.sh |

> 💡 Aprovecha tu entorno de trabajo: casi todo lo que estudias aquí tiene un equivalente directo en OpenShift (SCC ↔ PSA, `oc adm policy` ↔ RBAC, Compliance Operator ↔ kube-bench, ACS/StackRox ↔ escaneo de imágenes y runtime). Pero practica **en kubeadm vanilla**: el examen no tiene `oc` ni operadores que hagan el trabajo por ti.

---

## 12. Estrategia el día del examen

### Antes

- Revisa la versión de Kubernetes del examen y la lista de documentación permitida.
- Prueba el *system check* de PSI con el mismo equipo, red y cámara.
- Mesa vacía, una sola pantalla (o la externa con el portátil cerrado según las reglas vigentes), DNI/pasaporte a mano.

### Durante: gestión del tiempo

Con ~16 tareas en 120 min tienes **~7 min por tarea**.

1. **Primera pasada (≈ 70 min):** haz todo lo que veas claro. Si una tarea pasa de 8–10 min, márcala (*flag*) y sigue.
2. **Segunda pasada (≈ 35 min):** vuelve a las marcadas, empezando por las de mayor peso.
3. **Últimos 10–15 min:** verifica que el apiserver de cada clúster tocado está sano y que los ficheros de salida pedidos existen en la ruta exacta.

### Durante: higiene

- Ejecuta **siempre** el cambio de contexto de cada tarea, aunque creas estar en el correcto.
- Lee el enunciado dos veces: namespace, nombre exacto de recursos, ruta de ficheros de salida, **en qué máquina** debe quedar el fichero.
- Backup antes de tocar cualquier manifest del control plane.
- Si el apiserver no vuelve en ~2 min y no ves el error, **restaura el backup**, márcala y sigue. Un clúster roto puede costarte otras tareas de ese mismo clúster.
- No reinicies nodos.
- Puntuación parcial: muchas tareas se corrigen por subapartados. Haz lo que sepas aunque no completes todo.

---

## 13. Chuleta final (cheat sheet)

### Rutas

| Qué | Dónde |
| --- | --- |
| Static pods | `/etc/kubernetes/manifests/` |
| PKI | `/etc/kubernetes/pki/` (etcd en `pki/etcd/`) |
| Kubelet config | `/var/lib/kubelet/config.yaml` |
| Kubelet unit / flags | `/etc/systemd/system/kubelet.service.d/10-kubeadm.conf`, `/var/lib/kubelet/kubeadm-flags.env` |
| Perfiles seccomp | `/var/lib/kubelet/seccomp/` |
| Perfiles AppArmor | `/etc/apparmor.d/` |
| Logs de pods | `/var/log/pods/`, `/var/log/containers/` |
| Falco | `/etc/falco/falco.yaml`, `falco_rules.local.yaml`, `rules.d/` |
| containerd | `/etc/containerd/config.toml` |

### apiVersions que debes escribir sin dudar

| Objeto | apiVersion |
| --- | --- |
| NetworkPolicy | `networking.k8s.io/v1` |
| Ingress | `networking.k8s.io/v1` |
| Role/Binding | `rbac.authorization.k8s.io/v1` |
| CSR | `certificates.k8s.io/v1` |
| RuntimeClass | `node.k8s.io/v1` |
| EncryptionConfiguration | `apiserver.config.k8s.io/v1` |
| AdmissionConfiguration | `apiserver.config.k8s.io/v1` |
| Audit Policy | `audit.k8s.io/v1` |
| ValidatingAdmissionPolicy (+Binding) | `admissionregistration.k8s.io/v1` |
| KubeletConfiguration | `kubelet.config.k8s.io/v1beta1` |
| ConstraintTemplate (Gatekeeper) | `templates.gatekeeper.sh/v1` |
| Constraint (Gatekeeper) | `constraints.gatekeeper.sh/v1beta1` |
| CiliumNetworkPolicy | `cilium.io/v2` |
| PeerAuthentication (Istio) | `security.istio.io/v1` |

### Comandos de una línea

```bash
k auth can-i --list --as system:serviceaccount:<ns>:<sa> -n <ns>
k label ns <ns> pod-security.kubernetes.io/enforce=restricted
k get secrets -A -o json | k replace -f -
kube-bench run --targets master --check <id>
trivy image -q --severity HIGH,CRITICAL <img>
kubesec scan pod.yaml
kube-linter lint pod.yaml
aa-status ; apparmor_parser -q <fichero>
crictl ps ; crictl inspect <id> | jq .info.pid ; crictl logs <id>
journalctl -u kubelet -f
ss -tlnp
jq -c 'select(.verb=="delete")' audit.log
```

### Las 10 trampas que más puntos cuestan

1. Trabajar en el contexto/clúster equivocado.
2. Dejar el backup del manifest dentro de `/etc/kubernetes/manifests/`.
3. Añadir un flag con fichero al apiserver sin montar el directorio.
4. `identity` como primer provider en EncryptionConfiguration.
5. No re-cifrar los Secrets existentes.
6. Audit policy con la regla genérica arriba (primera coincidencia gana).
7. Perfil AppArmor/seccomp no cargado en el nodo donde cae el pod.
8. Aplicar PSA y no recrear los pods que ya existían.
9. Borrar un pod gestionado por un Deployment en lugar de escalar el Deployment.
10. Guardar el fichero de salida en el nodo cuando se pedía en el host base (o al revés).

---

## 14. Recursos recomendados

### Oficiales

- Currículo CKS: repositorio `cncf/curriculum` en GitHub (PDF por versión de Kubernetes).
- Página del examen y Candidate Handbook en `training.linuxfoundation.org`.
- Documentación: `kubernetes.io/docs/concepts/security/` como punto de partida.

### Práctica

- killer.sh (2 sesiones incluidas con el examen).
- Killercoda: escenarios CKS gratuitos.
- Tu propio laboratorio kubeadm (lo más valioso).

### Lectura y profundización

- *Certified Kubernetes Security Specialist (CKS) Study Guide* (Benjamin Muschko, O'Reilly).
- CIS Kubernetes Benchmark (descarga gratuita en cisecurity.org).
- Documentación de Falco, Trivy, AppArmor, Cilium (las mismas que podrás consultar en el examen: acostúmbrate a navegarlas).
- Microsoft Threat Matrix for Kubernetes y MITRE ATT&CK Containers.
- NSA/CISA Kubernetes Hardening Guide.

---

> **Última palabra del profesor:** el CKS se aprueba con las manos, no con los ojos. Cuando seas capaz de romper el apiserver a propósito, encontrar el fallo en los logs y dejarlo sano en menos de tres minutos, estarás listo para el 80 % del examen. El 20 % restante es leer bien los enunciados. Suerte, y nos vemos en el club de los Kubestronauts. 🚀
