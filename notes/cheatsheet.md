# CHEATSHEET.md

## Metodología de cada sesión

15 min - teoría
50 min - laboratorio
20 min - ejercicios sin mirar
10 min - troubleshooting
5 min - apuntes

## Apuntes

Para listar los servicios de API:
`kubectl get apiservices`

No es lo mismo la creación de un Pod que la creación de un Deployment.
Si piden crear un pod, `k run nginx-pod --image=nginx --restart=Never`
Ese `--restart=Never` fuerza la creación del pod y no del Deployment.

Para generar yaml en lugar de crear el recurso, usar `--dry-run=client -o yaml`
Funciona tanto en el kubectl run como en el kubectl create

Para validar el YAML antes de aplicarlo:
`kubectl apply -f file.yaml --dry-run=client -o yaml`

Para que se lance un comando al arrancar el contenedor:
añadir el flag --command -- `<command>`

Para escalar un Deployment: `k scale deployment <deployment> --replicas=<n>`

Para exponer un Deployment: `k expose deployment <deployment> --port=80 --type=NodePort`

Para crear un ConfigMap con una variable de entorno y usarlo en un pod:
`k create configmap app-config --from-literal=ENV=prod`
Editar el manifiesto del Deployment, incluir en la sección de contenedores:

```yaml
envFrom:
  - configMapRef:
      name: app-config
```

Para crear un Secret y usarlo en un pod:
`k create secret generic db-secret --from-literal=username=admin --from-literal=password=secret123`
Añadir el siguiente YAML al pod, pero cuidado:
El volumes va a la altura de containers, y el volumeMounts va dentro

```yaml
volumes:
  - name: secret-volume
    secret:
      defaultMode: 420
      secretName: db-secret

volumeMounts:
  - mountPath: /etc/db-secret
    name: secret-volume
    readOnly: true
```

Para crear un PVC y montarlo en un pod:
Nota: no se puede crear un PVC con kubectl, hay que escribir el YAML del PVC.
...

Para crear una NetworkPolicy y aplicarla:

Para usar Node Labeling y Node Selector:
