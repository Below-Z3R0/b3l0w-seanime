# Publicar b3l0w-seanime

Este documento es para quien publica. El usuario que solo corre el servicio
necesita el [README](../README.md).

## Cómo se construye

No hay build local: la imagen se arma en GitHub Actions usando el source
oficial de Seanime como contexto. El `Dockerfile` vive en este repo.

Desde Actions, ejecutar `seanime-image` con el tag de upstream **sin la `v`**
(por ejemplo `3.10.4`). El workflow:

1. clona `5rahim/seanime` en el tag indicado;
2. construye el `Dockerfile` de este repo con `seed/` como contexto adicional;
3. hace un smoke test del servidor;
4. publica `3.10.4`, `sha-<sha>` y `latest` en GHCR.

Para arm64, ejecutar `seanime-image-arm64`; publica tags `arm64-<version>` y
`arm64-sha-<sha>`.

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
