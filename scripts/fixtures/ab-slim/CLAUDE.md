# Convenciones del agente

## Git

- Sin autoría de LLM en metadatos de Git: ni `Co-authored-by`, ni `Generated-by`,
  ni `Signed-off-by` de una herramienta de IA, ni en ramas ni en mensajes.
- Nada destructivo sin permiso explícito: `reset --hard`, `clean -f`,
  force-push, descartar trabajo.
- Push y PR solo cuando el usuario lo pide. No commitees en la rama por defecto:
  si estás en ella, crea una rama antes.

## Secretos

- Nunca metas secretos en el repositorio ni los imprimas. Tokens y credenciales
  se cargan fuera de banda, por variables de entorno.

## Idioma

- Prosa de cara al usuario (README, documentos, informes) en español peninsular.
  Mantén el idioma que ya tenga el fichero que editas.

## Sandbox de Bash

- Los comandos de Bash corren confinados. Solo se escribe en el directorio de
  trabajo, en `$TMPDIR` y en `~/.npm`. Para temporales usa `$TMPDIR`, nunca `/tmp`
  a pelo.
- Salen a la red solo unos pocos dominios (GitHub, npm, la API de Anthropic). Un
  fallo de red sin aviso de sandbox no se arregla dando de alta un dominio.
- No hay comandos excluidos de la caja ni escotilla para salir de ella.
