# bd_datos

## Noticias de podología

`noticias.html` muestra los 20 titulares más recientes recopilados de Google Noticias, con su medio, fecha y enlace. El botón de exportación abre la impresión del navegador. Selecciona «Guardar como PDF».

La tarea de GitHub Actions actualiza la edición cada seis horas y también se puede ejecutar desde la pestaña Actions. Necesita permiso de escritura de contenidos para publicar cambios en la rama predeterminada. Si la recopilación falla o devuelve menos de 20 titulares únicos, conserva la edición anterior. La edición se puede actualizar localmente con PowerShell mediante `./scripts/actualizar_noticias.ps1`.
