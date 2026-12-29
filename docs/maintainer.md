# Publicar b3l0w-seanime

Este documento es para quien publica. El usuario que solo corre el servicio
necesita el [README](../README.md).

## Cómo se construye

No hay build local: la imagen se arma en GitHub Actions usando el source
oficial de Seanime como contexto. El `Dockerfile` vive en este repo.

Desde Actions, ejecutar `seanime-image` con el tag de upstream **sin la `v`**
(por ejemplo `3.10.6`). El workflow:

1. clona `5rahim/seanime` en el tag indicado;
2. construye el `Dockerfile` de este repo con `seed/` como contexto adicional;
3. hace un smoke test del servidor;
4. publica `<versión>`, `sha-<sha>` y `latest` en GHCR.

Para arm64, ejecutar `seanime-image-arm64`; publica tags `arm64-<versión>` y
`arm64-sha-<sha>`.

Para unir las dos plataformas bajo un solo tag, ejecutar `seanime-manifest`
con la misma versión. El manifest publica `<versión>` y `latest` apuntando
al índice multi-arquitectura.

## Reglas de los tags

| Tag | Uso |
|---|---|
| `<versión>` | versión fija; es el contrato para el usuario final |
| `latest` | alias de la última versión probada |
| `sha-<commit>` | trazabilidad exacta del build |

`latest` y la versión fija apuntan al mismo digest en cada publicación.

## Antes de publicar

1. Verificar que el tag existe en `5rahim/seanime`.
2. Revisar si upstream cambió el formato de la DB: el seed se copia **una sola
   vez** y una DB incompatible deja el servicio sin arrancar.
3. Si cambió el nombre de una variable de configuración, actualizar `seed/`.
4. Correr el smoke test del workflow y mirar el log, no solo el check verde.
5. Actualizar el tag por defecto de `compose.yaml`, `.env.example` y los
   tres workflows (`image.yml`, `image-arm64.yml`, `manifest.yml`).

El smoke test es `scripts/smoke-test.sh`, el mismo que corre el workflow
`seanime-image` y el que se puede correr local:

```bash
bash scripts/smoke-test.sh 3.10.6
```

## Orden de publicación

```text
seanime-image       →  <versión>, sha-<sha>, latest      (amd64)
seanime-image-arm64 →  arm64-<versión>, arm64-sha-<sha>  (arm64)
seanime-manifest    →  <versión>, latest                  (índice de las dos)
```

El manifest necesita que las dos imágenes de la versión existan. Si corre
antes, el índice queda apuntando a una plataforma inexistente.

## Después de publicar

```bash
docker pull ghcr.io/below-z3r0/b3l0w-seanime:<versión>
docker run --rm --entrypoint sh ghcr.io/below-z3r0/b3l0w-seanime:<versión> -c 'ls /data'
```

Y actualizar el tag que usa `compose.yaml` si corresponde.

## Pitfalls

| Problema | Causa |
|---|---|
| El seed no copia | `cp -rn` de BusyBox devuelve 0 y no copia; el entrypoint itera con `[ ! -e ]` |
| El build no encuentra el seed | el contexto es el source de Seanime; el workflow pasa `seed=./seed` |
| La imagen no se actualiza desde la UI | el updater escribe en la capa efímera; `disable_update_check=1` |
