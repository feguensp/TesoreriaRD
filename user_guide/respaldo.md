# Respaldo y recuperación

[Guía de usuario](README.md) · [Configurar accesos](configuracion.md)

**Antes de desinstalar, actualizar o cambiar de teléfono, guarde una copia fuera de la app.** Repita el respaldo cada semana y después de cada cierre. Solo el tesorero puede crear y restaurar respaldos. Un PDF o un Excel permite consultar información, pero no restaura el libro.

## Crear una copia que pueda recuperar

1. Abra **Iglesia → Crear un respaldo** y toque **Crear respaldo**.
2. Escriba y repita una clave de al menos 12 caracteres. Guárdela por separado. No es el PIN de su perfil ni el del teléfono. Puede verla mientras la escribe. Si la pierde, no podrá abrir ese archivo.
3. Si aparece **Faltan archivos**, revise el aviso. Los registros y montos están completos, pero pueden faltar documentos adjuntos. Conserve las copias anteriores.
4. Elija un destino privado fuera de la app. Busque un archivo con el nombre **Respaldo_Tesoreria_AAAA-MM-DD.tsrb** y compruebe que se guardó. Solo la app puede abrirlo, con su clave. No le cambie el contenido: si se altera, no se podrá recuperar. Para protegerse ante la pérdida del teléfono, guarde otra copia en un lugar seguro fuera del dispositivo.

El respaldo incluye los libros, datos y logo de la iglesia, perfiles, agenda, historial, actas, soportes disponibles e informes. La versión 1.0.0 no puede abrir los respaldos creados con la 1.1.0. La 1.1.0 sí abre los anteriores.

## Restaurar o cambiar de equipo

> **Restaurar reemplaza el libro completo, incluidos los perfiles.** Si el equipo de destino ya tiene datos que desea conservar, haga primero un respaldo aparte. La restauración no combina dos libros.

1. Abra la app en el equipo de destino. Entre en **Iglesia → Restaurar desde un respaldo → Restaurar desde un archivo**.
2. Seleccione el archivo `.tsrb` e introduzca la clave usada al crearlo. También sirven los `.json` de versiones anteriores. Los más antiguos se abren sin clave y cualquiera puede leer sus nombres y montos. Manténgalos en un lugar privado.
3. Revise el resumen de ingresos y egresos antes de tocar **Restaurar**. Si no corresponde a la copia esperada, cancele.
4. Tras **Datos restaurados**, entre con los perfiles de la copia y su PIN. Los que vienen de la versión 1.0.0 entran con su clave anterior. Compruebe el año, el saldo de **Inicio**, los últimos movimientos y los documentos importantes antes de borrar o entregar el teléfono anterior.

## Resolver problemas

| Mensaje o situación | Qué hacer |
|---|---|
| **Clave incorrecta o respaldo dañado** | Verifique que eligió el archivo correcto y la clave de ese respaldo. Pruebe otra copia si sigue sin abrirse. |
| **No se pudieron leer los datos** | Use **Reintentar**. Si persiste, revise las copias legibles del dispositivo o elija **Restaurar un respaldo**. |
| Necesita volver a un estado anterior | Revise **Copias automáticas en el dispositivo** en **Respaldo y restauración**. Compruebe la fecha y los totales. Los cambios posteriores a la copia se perderán al restaurarla. |
| Desinstaló la app | Reinstálela y restaure el archivo externo. Las copias automáticas se borran al desinstalar. |

## Cerrar sesión o borrar datos

**Iglesia → Cerrar sesión** conserva la información y pide el PIN del perfil para volver a entrar. Si todavía no hay perfiles, cree uno primero.

**Iglesia → Eliminar todos los datos** borra todos los años, perfiles, directorio, agenda, bitácora y copias automáticas del dispositivo. La acción es irreversible. Si necesita vaciar la app, guarde primero una copia externa y compruébela. Luego escriba el texto de confirmación que muestra la pantalla. Los respaldos externos se conservan.
