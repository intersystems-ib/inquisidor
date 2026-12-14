# Inquisidor

Aplicación de consulta de contratación pública con InterSystems IRIS como backend
y Angular como frontal. Importa los ficheros ATOM de la plataforma, conserva todos
los lotes y resultados y permite consultar adjudicatarios, organismos y CPV.

## Instalación desde cero

Requisitos: Docker con contenedores Linux, Docker Compose y una licencia IRIS válida.
La configuración está preparada para una instalación vacía. No incluye migración ni
reconstrucción de registros de versiones anteriores.

1. Coloca la licencia de construcción en `iris/iris.key` y la de ejecución en
   `iris/shared/iris.key`. Ambos archivos deben contener una licencia vigente y
   están excluidos de Git.
2. Desde la raíz del proyecto:

   ```console
   docker compose build
   docker compose up -d
   ```

3. Abre el [portal de IRIS](https://localhost:8443/csp/sys/%25CSP.Portal.Home.zen?$NAMESPACE=INQUISIDOR)
   y la producción `Inquisidor.Production`. El usuario inicial es `superuser` y la
   contraseña inicial `SYS`.
4. Deposita los ATOM o ZIP en `iris/shared/in/`. La producción utiliza únicamente el
   importador `Inquisidor.BP.XMLToLicitacion`. Hay una muestra en
   `iris/shared/example/example.atom`. `Inquisidor.BS.ImportZipFile` permite
   configurar la descarga periódica de los ZIP oficiales.
5. Abre el [frontal](https://localhost/home).

La importación, consultas, indicadores de riesgo y revisiones están implementados
en ObjectScript. Se conserva la descarga HTTP en Python embebido dentro del
adaptador existente de IRIS, con `requests` instalado desde `requirements.txt`.
No se utilizan ficheros `.py` independientes del proyecto. El Dockerfile incluye
también el proveedor oficial `intersystems-iris-automl` para IntegratedML.
El proveedor se instala desde el
registro de InterSystems en `/usr/irissys/mgr/python`, con permisos de `irisowner`,
siguiendo la [documentación de instalación de AutoML](https://docs.intersystems.com/iris20264/csp/docbook/DocBook.UI.Page.cls?KEY=GIML_Configuration_Providers).
La versión del proveedor se fija en `AUTOML_VERSION=1.0.3` y puede cambiarse con un
argumento de construcción al actualizarlo y repetir la prueba completa.
Con `%SYS` durable, el arranque ejecuta `automl-durable.sh` mediante `--after`:
enlaza `durable/mgr/python/iris_automl` con el paquete de la imagen. AutoML busca
allí sus clasificadores; instalarlo únicamente en la imagen no basta en este modo.
El enlace es idempotente y no modifica las bases de datos. El script no sustituye
una instalación manual que ya ocupe esa ruta. Si se personaliza el comando de
arranque, debe conservarse el argumento `--after /opt/irisapp/bin/automl-durable.sh`.
Las dependencias internas del proveedor son parte de AutoML: el proyecto no añade
ficheros Python de entrenamiento, validación o predicción. El flujo de modelos
sigue en ObjectScript y en la producción de interoperabilidad. No se descargan
pesos de vectorización ni se instala TensorFlow. El contexto Docker excluye datos
durables, carpetas de entrada y archivos locales ajenos a la imagen.

Los directorios `iris/shared/durable` y `webgateway/shared/durable` guardan los datos
de ejecución. La instalación vacía requiere directorios nuevos; el código no borra
bases de datos existentes automáticamente.

Para reconstruir y recrear los servicios del proyecto tras un cambio:

```console
docker compose build iris angular
docker compose up -d --no-deps --force-recreate iris angular
```

Con un namespace durable ya existente, reconstruir la imagen **no sustituye las
clases compiladas guardadas en la base de datos**. Para aplicar cambios del modelo
y del importador, abre una sesión después de reconstruir:

```console
docker compose exec iris iris session IRIS -U INQUISIDOR
```

Ejecuta en esa sesión:

```objectscript
set sc=##class(Ens.Director).StopProduction()
if $SYSTEM.Status.IsOK(sc) { set sc=$SYSTEM.OBJ.Load("/opt/irisapp/src/Inquisidor/Setup/ImportModel.cls","ck") }
if $SYSTEM.Status.IsOK(sc) { set sc=##class(Inquisidor.Setup.ImportModel).Install() }
do $SYSTEM.Status.DisplayError(sc)
if $SYSTEM.Status.IsOK(sc) { set sc=##class(Ens.Director).StartProduction("Inquisidor.Production") }
do $SYSTEM.Status.DisplayError(sc)
```

El instalador conserva la definición de producción y sus componentes personalizados,
incluido el servicio de descarga. En `Licitaciones_IN`, los ajustes del adaptador
deben ser `Charset=Binary` y `FileSpec=*.atom;*.zip` para capturar ambos formatos.
Si aparece una referencia a `Inquisidor_Object.LicitacionTemp`, sigue ejecutándose
el importador antiguo: la solución es recargar las clases actuales, sin recrear
aquella tabla temporal. Esto no migra registros del modelo antiguo ni borra datos.

La imagen base de IRIS se selecciona con el argumento `IMAGE` de `iris/Dockerfile`.
Se puede fijar una imagen concreta mediante `docker compose build --build-arg
IMAGE=<imagen> iris`.

## Modelo e importación

La captura continúa en `Inquisidor.Production`, mediante `Licitaciones_IN` y el
proceso existente `Inquisidor.BP.XMLToLicitacion`. No hay un importador externo.
`Licitaciones_IN` vigila `*.atom;*.zip` en `/iris-shared/in/`; utiliza los directorios
`processed`, `work` y `error` bajo `/iris-shared`, creados al iniciar la producción.
El proceso lee el stream entregado por el servicio, sin depender de que el archivo
original siga en la carpeta de entrada. Los ZIP se recorren por miembros, importando
cada ATOM con el mismo código y eliminando su copia temporal al terminar. No se
descomprime todo el ZIP en memoria ni se ejecutan comandos de shell construidos
con sus nombres. El adaptador existente descarga con `requests` en Python embebido,
verifica los certificados TLS y publica el ZIP con un renombrado atómico.

Las tablas de `Inquisidor_Object` son:

| Tabla | Contenido |
| --- | --- |
| `Expediente` | Identificador ATOM, número de expediente, organismo, procedimiento, presupuestos y plazos generales. |
| `Lote` | Todos los lotes con presupuesto, moneda, territorio y duración propios. |
| `ResultadoAdjudicacion` | Todos los resultados, también los que no tienen ganador, con referencia al lote, fechas, importes y concurrencia. |
| `Adjudicatario` | Todos los ganadores e identificadores de cada resultado. |
| `CodigoCPV` | Todos los códigos del expediente y de sus lotes. |
| `Publicacion` | Fechas, medios y referencias de publicación. |
| `VersionExpediente` | Cada entrada y baja ATOM, XML en un stream, procedencia, huellas SHA-256 y versión del parser. |

El catálogo `CPV` se consulta como tabla externa sobre `iris/shared/cpv/codes.csv`.
`Inquisidor.Setup.CPV.Install()` crea su servidor y tabla si faltan; también se
ejecuta desde el instalador del modelo. La búsqueda admite prefijos numéricos de
hasta ocho dígitos y conserva los ceros iniciales. Los fallos del catálogo devuelven
un error de servidor, en lugar de presentarse como un filtro inválido (HTTP 400).

Se conservan NIF, DIR3, identificador y jerarquía del organismo; tipo de contrato,
procedimiento, urgencia y sistema de contratación; moneda e importes con ocho
decimales; duración y unidad; fechas límite y de adjudicación; número de ofertas,
pymes, comunitarias y extracomunitarias; ofertas mínima y máxima e indicadores de
ofertas anormalmente bajas y adjudicación a pymes. Los valores ausentes permanecen
como `NULL`, distintos de cero y falso. Los códigos conservan sus valores de origen.

Cada expediente se actualiza en una transacción protegida frente a importaciones
simultáneas del mismo identificador. Volver a importar un archivo no duplica datos.
Las versiones anteriores se archivan sin sobrescribir las nuevas; contenidos
diferentes con la misma fecha de actualización provocan un error para revisión.
Las bajas retiran el expediente de las búsquedas y conservan sus resultados para
auditoría. Si falla una entrada, se revierte esa entrada y se propaga el error a la
producción; las entradas anteriores ya confirmadas permanecen guardadas.

El XML archivado conserva el contenido de cada entrada, aunque puede cambiar su
serialización y sus prefijos. La huella del archivo identifica el fichero original.
Criterios de adjudicación, modificaciones y otros documentos permanecen en ese XML;
todavía no tienen tablas específicas.

## API y frontal

- `POST /api/inquisidor/getTenders`: expedientes con resultados de adjudicación.
- `POST /api/inquisidor/getPublished`: expedientes cuyo estado de origen es `PUB`.
- `GET /api/inquisidor/getExpediente?id=<identificador ATOM codificado>`: detalle completo.
- `GET /api/inquisidor/getWinners?filter=<texto>`: adjudicatarios.
- `GET /api/inquisidor/getContractors?filter=<texto>`: organismos.
- `GET /api/inquisidor/getCPV?filter=<prefijo>`: catálogo CPV.

Las búsquedas reciben `{ "filtros": { "titulo": "texto", "cpvs": [], "empresas": [],
"contratantes": [] } }` y devuelven una fila por expediente, con su identificador,
número de lotes y resultados, estado, moneda, fechas e importes. La búsqueda por
texto consulta el título sin distinguir mayúsculas; los filtros recorren todos los
CPV y ganadores, incluidos los resultados compartidos. El importe resumido suma
cada resultado una sola vez; permanece en `null` si falta algún importe o moneda o
si las monedas difieren.

El detalle devuelve `expediente`, `lotes`, `resultados`, `cpvs`, `publicaciones` y
`versiones`. Los campos conservan los nombres del modelo IRIS. Los importes se
serializan como cadenas decimales; los valores desconocidos son `null` y los
indicadores son booleanos. `ClaveLote` asocia resultados y CPV con el lote. Una
referencia desconocida queda sin asociación, conservando el `IdLote` original.
Cada resultado incluye sus `Adjudicatarios` y, si hay presupuesto comparable no
nulo y moneda coincidente, `VariacionPresupuestoPorcentaje`.

El frontal abre el detalle desde las tarjetas móviles o las tablas y conserva la
búsqueda al cerrarlo. Se distinguen lotes sin resultados, resultados sin ganadores
y resultados sin lote conocido. Los errores permiten reintentar sin abandonar la
pantalla. Las publicaciones enlazan a la fuente; el historial no expone rutas del
servidor ni el XML archivado. Peticiones inválidas devuelven HTTP 400, identificadores
inexistentes HTTP 404 y errores internos HTTP 500 con un mensaje genérico. Se mantiene
la autorización de la aplicación REST.

Las gráficas (`getDashboardStatistics`, `getStatistics`,
`getStatisticsContractors` y `getYears`) consultan directamente el modelo nuevo.
Suman resultados vigentes con adjudicatario, fecha, importe y moneda EUR informados, sin multiplicar
los importes por CPV ni por ganador. El análisis individual de adjudicatarios excluye
los resultados compartidos porque el origen no informa del reparto entre empresas.
Los totales por organismo y de la pantalla inicial sí los incluyen una sola vez.

## Indicadores para priorizar revisiones

La importación calcula una evaluación por expediente y la guarda en la misma
transacción que sus datos. Búsquedas y detalle incluyen `riesgo`; el resumen se lee
en lotes, sin recalcular reglas ni consultar un modelo para cada fila. El detalle
muestra criterios, evidencia del resultado y lote afectados, base de comparación,
datos faltantes y problemas de calidad de la fuente. El frontal permite ordenar
por prioridad y filtrar los expedientes con señales, también en móvil.

Estas señales no demuestran amaño ni ilegalidad. Son heurísticas iniciales para
revisión humana, no un dictamen jurídico. Su diseño sigue el enfoque de indicadores
para investigar descrito por la [OCDE](https://www.oecd.org/en/publications/anti-corruption-and-integrity-outlook-2026_16708b78-en/full-report/component-14.html).
Los umbrales y pesos siguientes son parámetros propios de esta aplicación, todavía
sin calibrar ni validar empíricamente por sector o procedimiento.

| Indicador | Criterio en reglas 1.0 | Familia | Peso |
| --- | --- | --- | ---: |
| Oferta única | Un resultado con adjudicatario y una oferta recibida. | Concurrencia | 35 |
| Dos ofertas | Un resultado con adjudicatario y dos ofertas recibidas. | Concurrencia | 15 |
| Importe próximo al presupuesto | Entre el 99 % y el 100 % del presupuesto comparable. | Precio | 10 |
| Importe superior al presupuesto | Más del 101 % del presupuesto comparable; revisar también el dato de origen. | Precio | 35 |
| Plazo corto | Menos de 7 días naturales entre el primer DOC_CN y la fecha límite. No es un plazo legal mínimo. | Plazo | 20 |
| Ofertas anormalmente bajas | La fuente activa su indicador; no se atribuye automáticamente a la oferta ganadora. | Ofertas | 10 |

La puntuación suma el máximo de cada familia, no todas las señales: múltiples lotes
con oferta única no multiplican el peso y los indicadores de precio no se acumulan.
El rango es 0–100 puntos: prioridad alta desde 50, media desde 25, baja si hay señales
con menos de 25. Cero significa «sin señales detectadas en los datos evaluados»;
no significa ausencia de riesgo. No es una probabilidad.

Si no se puede hacer ninguna comprobación, `puntuacion` es `null` y el nivel indica
datos insuficientes. Si faltan datos en parte del expediente se muestra evaluación
parcial, sin convertir ausencias en ceros. Los expedientes dados de baja no puntúan.
Las comparaciones usan el presupuesto del lote y la misma moneda, prefiriendo pares
de importes sin impuestos y recurriendo a pares con impuestos si no están disponibles.
Un lote desconocido nunca recibe el presupuesto global como sustituto. Los
presupuestos nulos o no positivos impiden la comparación.

El plazo usa fechas de anuncios `DOC_CN` (anuncio de licitación en la
[documentación de la plataforma](https://contrataciondelestado.es/b2b/DGPE_PLACE_WS_OC_DocumentoTecnico.v3.16.pdf)),
nunca la fecha ATOM `updated` ni un anuncio de adjudicación. Se toma el primer anuncio
disponible y la fecha límite vigente: no se reconstruye el efecto de cada prórroga
o rectificación. Las fechas incompletas o incoherentes no generan una señal de plazo.

`Inquisidor_Riesgo.Analisis` conserva la huella del XML de origen, versiones de reglas
y características, fecha de evaluación, puntuación, cobertura, características SQL y
el detalle JSON en un stream. Una actualización sustituye su evaluación; una versión
antigua no la sobrescribe. Reimportar una versión idéntica no cambia la evaluación
si sus versiones de reglas y características coinciden. Al modificar umbrales o
características se debe incrementar su versión, actualizar la producción y
volver a procesar los archivos correspondientes. La evaluación actual no constituye
un archivo histórico de todas las evaluaciones anteriores; los XML de origen sí se
conservan.

Todavía no se calculan concentración histórica por organismo, rotación de empresas,
fraccionamiento o relaciones entre licitadores. Tampoco se interpretan los códigos
de procedimiento como infracciones ni se evalúan criterios contenidos solo en los
pliegos. Esos análisis requieren reglas y fuentes adicionales.

## IntegratedML desde la producción de interoperabilidad

La evaluación funciona sin modelos entrenados ni dependencias de aprendizaje
externas. La instalación comienza **sin modelo activo**. La pantalla **Modelo
predictivo** permite comprobar etiquetas, entrenar, validar y activar candidatos.
No se ejecutan `CREATE MODEL`, `TRAIN MODEL` ni predicciones al importar.

- `Inquisidor_Riesgo.Analisis` contiene un contrato SQL de características 1.0:
  cantidades de lotes, resultados y registros de adjudicatario; mínimo y fracción
  de ofertas únicas entre resultados con ofertas informadas; cobertura de esos
  datos; mínimo y máximo de ratios de adjudicación comparables; plazo de
  presentación; indicador de ofertas bajas y su cobertura; códigos de
  procedimiento, urgencia, tipo de contrato y división CPV del expediente.
- `Inquisidor_Riesgo.Revision` conserva etiquetas **humanas**: expediente, huella de
  origen, versión de características, `RequiereRevision`, autor, fecha y notas.
  La pantalla **Revisar alertas** permite registrar estas decisiones y comentarios;
  no se crean etiquetas automáticas. El objetivo es «requiere revisión humana», no
  «corrupción confirmada».
- `Inquisidor_Riesgo.Entrenamiento` une características y etiquetas de la misma
  versión exacta del origen. Solo admite expedientes activos con resultados,
  etiqueta no nula y autor y fecha informados. Una etiqueta negativa es válida;
  una etiqueta sin decisión no es un negativo. Tras actualizar el expediente, su
  etiqueta anterior se conserva para auditoría pero deja de alimentar esa vista.
  La puntuación y los indicadores calculados no se utilizan como etiquetas ni como
  columnas de entrada, y tampoco se incluyen los identificadores de origen.

La vista contiene las últimas versiones que aún coinciden con una etiqueta. El
gestor congela cohortes independientes de entrenamiento y validación. Las
características son **posteriores a la publicación de resultados**:
no deben usarse para afirmar predicciones anteriores a la adjudicación. Hay que
evitar mezclar versiones o lotes del mismo expediente entre conjuntos y revisar
sesgos por organismo, sector y procedimiento. Los pesos iniciales y los resultados
de reglas no sustituyen decisiones humanas independientes.

El flujo de IntegratedML está implementado en **ObjectScript**, sin ficheros Python
de entrenamiento, validación o predicción. Todas sus peticiones atraviesan los
componentes de `Inquisidor.Production`:

1. `ML_API` (`Inquisidor.BS.ModeloML`): entrada desde REST con la identidad del
   usuario autenticado; no acepta un autor indicado en el JSON.
2. `ML_Coordinador` (`Inquisidor.BP.ModeloML`): comprueba datos, permisos y edición,
   congela el conjunto y envía el trabajo asíncrono al motor. Atiende también las
   consultas de estado, la activación y la inferencia.
3. `ML_Motor` (`Inquisidor.BO.ModeloML`): ejecuta SQL nativo `CREATE MODEL`,
   `TRAIN MODEL ... NOT DEFAULT` y `VALIDATE MODEL`, guarda resultados y registra
   fallos en el log de interoperabilidad. Tiene una única cola de ejecución.

Las solicitudes usan `Inquisidor.Msg.MLRequest` y `MLResponse`; se pueden seguir en
la traza visual de la producción. La pantalla consulta el progreso mientras la
operación trabaja. Una producción detenida devuelve servicio no disponible; no
se ejecutan procesos alternativos fuera de interoperabilidad.

Cada ejecución guarda sus características y etiquetas en `MuestraML`, y su informe
en `EjecucionML`. Se reserva aproximadamente el 30 % más reciente, según la fecha
de disponibilidad de datos y revisión. Se agrupa por órgano (NIF, DIR3, identificador
de plataforma o nombre) y número de expediente normalizado. Se excluyen los grupos
que cruzan el corte temporal y los registros sin fecha o grupo identificable. El
agrupamiento depende de la calidad de estos identificadores y no resuelve alias
inconsistentes del origen. Las vistas del modelo solo contienen las 16
características y la etiqueta: no incluyen notas, autor, identificadores o puntuación.
Las etiquetas booleanas humanas se conservan como tales en las muestras. Solo las
vistas de entrada al modelo las convierten en categorías de texto `0` y `1`; esto
evita referencias de escalares NumPy en `PREDICT` y en las métricas nativas de esta
combinación de IRIS y AutoML. La API sigue devolviendo la decisión como booleano.

La política operativa inicial **1.0** exige:

| Control | Mínimo |
| --- | --- |
| Etiquetas utilizables tras las exclusiones | 200 |
| Entrenamiento | 120 casos, 30 de cada clase, 50 grupos |
| Validación posterior | 50 casos, 15 de cada clase, 20 grupos |
| Precisión positiva / sensibilidad | 80 % / 70 % |
| F1 / exactitud equilibrada / AUC | 0,75 / 75 % / 0,75 |
| Límite inferior de Wilson al 95 %: precisión / sensibilidad | 60 % / 50 % |

Se muestran la matriz de confusión y métricas calculadas sobre todas las
predicciones reservadas, junto al informe nativo de IntegratedML. El navegador no
puede enviar métricas, umbrales, SQL ni nombres de modelos. La activación es manual:
el servidor vuelve a comprobar datos, calidad, versiones, huella de las muestras,
vigencia de etiquetas y existencia del artefacto entrenado. Los criterios son
operativos iniciales y no garantizan generalización ni legalidad. Antes de uso real
hay que evaluar una cohorte representativa por órgano, CPV y periodo; reutilizar
repetidamente la misma validación puede sobreajustar la selección de candidatos.

La versión activa se registra en `ConfiguracionML` con control de edición. Un
candidato fallido no la sustituye. Modificar una revisión utilizada por el modelo
lo desactiva en la misma transacción; los cambios se comprueban también antes de
predecir. `EventoML` conserva la auditoría. Se pueden cerrar ejecuciones cuyo
proceso haya desaparecido tras 60 segundos, sin finalizar procesos vivos. La
pantalla muestra las últimas 20 ejecuciones; la base de datos conserva las demás.

Todos los usuarios autenticados pueden consultar. Para gestionar modelos deben
figurar en la lista del servidor (usuarios IRIS separados por comas):

```text
INQUISIDOR_RISK_ML_ADMINS=superuser
INQUISIDOR_RISK_ML_DISABLED=0
```

`DISABLED=1` impide nuevos entrenamientos, activaciones e inferencias, y permite
desactivar la versión actual. Las antiguas variables `ENABLED`, `TRAINED` y
`FEATURE_VERSION` ya no activan modelos. Es necesario que imagen, licencia,
proveedor y permisos nativos permitan IntegratedML; acceder al catálogo no prueba
que el proveedor pueda entrenar. No se instalan TensorFlow ni modelos de
vectorización. Sin modelo disponible, los indicadores explicables siguen funcionando
y no se inventa una probabilidad. Las predicciones se muestran en el detalle,
separadas de las reglas, para expedientes activos posteriores a los resultados.

| Endpoint POST autenticado | Cuerpo |
| --- | --- |
| `/api/inquisidor/mlStatus` | `incluirDatos` opcional (booleano, por defecto true). |
| `/api/inquisidor/mlTrain` | `{}`; el servidor congela y comprueba la cohorte. |
| `/api/inquisidor/mlActivate` | `id` de ejecución y `numeroEdicion` de configuración. |
| `/api/inquisidor/mlDeactivate` | `numeroEdicion` de configuración. |
| `/api/inquisidor/mlRecover` | `id` de ejecución interrumpida. |

Las operaciones de gestión requieren estar en `ADMINS`. Los bloqueos de datos,
calidad o concurrencia devuelven 409; la falta de autorización, 403. La sintaxis nativa
sigue la documentación de
[CREATE MODEL](https://docs.intersystems.com/irislatest/csp/docbook/DocBook.UI.Page.cls?KEY=RSQL_createmodel),
[TRAIN MODEL](https://docs.intersystems.com/irislatest/csp/docbook/DocBook.UI.Page.cls?KEY=RSQL_trainmodel)
y [VALIDATE MODEL](https://docs.intersystems.com/irislatest/csp/docbook/DocBook.UI.Page.cls?KEY=RSQL_validatemodel).
Las consultas de [iris/sql/risk-integratedml.sql](iris/sql/risk-integratedml.sql)
son diagnósticos de solo lectura; la activación se realiza desde el gestor.

## Bandeja de revisión humana

La opción **Revisar alertas** del menú abre una bandeja con paginación en el servidor,
ordenada por prioridad descendente. Muestra expedientes activos con señales y permite
filtrar por estado (pendiente, requiere revisión, no requiere revisión o todas),
prioridad mínima y texto del título u organismo. Los filtros se aplican al pulsar
su botón y se mantienen al pasar de página. Después de guardar se actualiza la
bandeja; si la última fila de una página deja de estar pendiente, la página se ajusta.

Al abrir una revisión se muestran las evidencias de las reglas y un acceso al
expediente completo. Para favorecer decisiones independientes, esta pantalla no
consulta ni muestra estimaciones predictivas de IntegratedML. El revisor puede:

- Guardar **sí** o **no** con una justificación: ambas decisiones son etiquetas
  válidas si la versión contiene resultados y cumple el contrato del entrenamiento.
- Guardar **pendiente** con un comentario: conserva el trabajo sin generar un
  negativo artificial. Cambiar una decisión existente a pendiente retira su etiqueta
  del conjunto actual, conservando el historial.

Los comentarios son obligatorios, con contenido no vacío y un máximo de 8000
caracteres. La decisión inicial es pendiente: no se deriva de la puntuación ni de un
modelo. El servidor obtiene el autor del usuario autenticado de IRIS (`$USERNAME`)
y asigna la fecha UTC; ignora cualquier autor o fecha que se envíe en el cuerpo.
Se utiliza la autenticación existente de la aplicación REST.

Cada guardado comprueba la huella de origen, la versión de características y el
número de edición abierto. Comparte con el importador el bloqueo del expediente y
guarda la decisión y un evento en `Inquisidor_Riesgo.RevisionEvento` en una sola
transacción. La API no modifica ni elimina eventos anteriores. El formulario muestra
las últimas 50 ediciones y su total; las anteriores permanecen en la base de datos.
Se distinguen revisiones de la versión actual y de versiones anteriores.

Si otro revisor guarda primero, o cambia el expediente, la API devuelve HTTP 409 y
no sobrescribe su trabajo. El formulario conserva los comentarios ante el error.
Al recargar, el borrador anterior se muestra aparte, sin aplicarlo automáticamente
a una nueva versión. Este borrador se mantiene en memoria mientras el diálogo siga
abierto, no es un autoguardado persistente. Cerrar con cambios pendientes solicita
descartarlos explícitamente. Las bajas no admiten nuevas decisiones.

Endpoints, todos con cuerpo JSON y bajo la autenticación de la aplicación:

| Endpoint POST | Cuerpo |
| --- | --- |
| `/api/inquisidor/getRiskReviewQueue` | `estado`, `texto`, `prioridadMinima`, `pagina` (desde 0), `tamanoPagina` (10, 25 o 50). |
| `/api/inquisidor/getRiskReview` | `id` del expediente. Devuelve contexto de versión, decisión, autor, historial y aptitud de la etiqueta para entrenamiento. |
| `/api/inquisidor/saveRiskReview` | `id`, `huellaOrigen`, `versionCaracteristicas`, `numeroEdicion` (0 si no existe revisión), `requiereRevision` (booleano o null), `comentarios`. |

Los valores inválidos devuelven 400; guardar sin identidad autenticada, 401;
un expediente inexistente, 404; y los conflictos de edición o versión, 409.
La vista de entrenamiento incorpora únicamente la última decisión explícita de la
versión actual apta. Las revisiones anteriores se conservan, pero no se mezclan con
las características de un expediente actualizado. Guardar etiquetas no inicia ni
reentrena modelos automáticamente.

Las etiquetas recogidas desde esta bandeja proceden de una población seleccionada
por las reglas de alerta. Antes de entrenar o generalizar el modelo a todas las
licitaciones hay que evaluar ese sesgo de selección y disponer de una validación
representativa del uso previsto.

## Pruebas

Las comprobaciones de backend se ejecutan desde clases de IRIS en una instancia
desechable; no deben ejecutarse sobre las bases de datos del usuario. La prueba
del descargador utiliza Python embebido en una clase, sin ficheros `.py` externos.
Para revisar la importación al desplegar, depositar primero un ATOM pequeño en la
carpeta de entrada y comprobar los mensajes de `Licitaciones_IN` y
`Inquisidor.BP.XMLToLicitacion` en la producción. El ZIP real de 2020 no forma parte
de las pruebas locales por su volumen.

Para repetir las comprobaciones del importador y la API:

```powershell
docker build --target automl-runtime --build-arg IMAGE=containers.intersystems.com/intersystems/iris-community:2026.3 -f iris/Dockerfile -t inquisidor-automl:test .
./iris/tests/run_native_tests.ps1
```

El ejecutor monta únicamente las clases, las pruebas, `shared/cpv` y `shared/example` en solo
lectura. Arranca la producción existente en una instancia vacía, entrega
`example.atom` a su servicio de ficheros y repite la entrada mediante un ZIP creado
con ese mismo ejemplo. Comprueba 304 expedientes, 310 versiones, 210 lotes,
236 resultados y 226 adjudicatarios, además de consultas, alertas, revisiones y
conflictos de edición. Incluye casos sintéticos de versiones, bajas, referencias
desconocidas, varios ganadores y precisión decimal. Comprueba también el descargador
embebido con respuestas HTTP simuladas, errores y cortes, sin descargar datos reales.
Elimina el contenedor y el
ZIP temporal al terminar; no monta `shared/in` ni utiliza el ZIP anual.

La batería de modelos incluye `MLTests.cls`, escrita en ObjectScript, y una producción de
prueba con servicio, proceso y operación reales. Comprueba reparto temporal,
congelación, métricas, permisos, bloqueo de activación y retirada por cambios de
etiqueta. Para exigir el ciclo real de AutoML, desde PowerShell:

```powershell
docker build --target automl-runtime --build-arg IMAGE=containers.intersystems.com/intersystems/iris-community:2026.3 -f iris/Dockerfile -t inquisidor-automl:test .
./iris/tests/run_automl_tests.ps1
```

La etapa `automl-runtime` es la misma que hereda la imagen de aplicación e incluye
el proveedor, sin requerir licencia empresarial para esta prueba. El ejecutor es
PowerShell y las pruebas son ObjectScript; no utiliza ficheros Python. Crea un
contenedor desechable sin red ni puertos, con 4 GB y 2 CPU, monta el proyecto en
solo lectura y lo elimina al terminar. Activa también el modo durable de IRIS,
con un directorio temporal interno, sin montar los datos del usuario. Usa 200
etiquetas **sintéticas** (140 para
entrenamiento y 60 posteriores para validación). Exige que `ML_Motor` entrene un
artefacto real, conserve métricas nativas, permita activarlo por el coordinador,
prediga ambas clases y deje de predecir tras desactivarlo. También prueba la
reactivación y la retirada al corregir etiquetas. No admite omitir el proveedor ni
sustituir el informe por métricas inventadas.

El informe se guarda en `iris/tests/results/automl-e2e.json` (excluido de Git).
Los datos están diseñados para comprobar la conexión completa del sistema; sus
métricas no estiman la capacidad de detectar riesgos en licitaciones reales.

La operación selecciona `%AutoML` explícitamente antes de entrenar. Además de los
umbrales independientes, el servidor exige en el informe nativo precisión positiva
≥ 80 %, sensibilidad ≥ 70 %, F1 y exactitud ≥ 75 %, clases `0`/`1` y soporte completo.
Comprueba también que `PREDICT` coincide con las probabilidades de ambas clases.
El AUC de aceptación se calcula sobre las probabilidades reservadas; el informe
nativo se conserva tal como lo devuelve IRIS, incluso sus campos AUC sin datos.

En `inquisidor-ui`:

```console
npm run typecheck
npm run build
npm run test:responsive
```

La última orden ejecuta la batería en Chrome sin ventana con dos tamaños de
navegador, escritorio y móvil. Requiere Chrome instalado o `CHROME_BIN` apuntando a
su ejecutable. Incluye agrupación por lotes, ganadores múltiples, referencias
desconocidas, errores recuperables, precisión decimal y ancho de 320 píxeles.
