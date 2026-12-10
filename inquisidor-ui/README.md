# Inquisidor UI

Frontal Angular 21 con Angular Material y ngx-charts para consultar y analizar
licitaciones almacenadas en InterSystems IRIS.

## Requisitos e instalación

Usar Node.js 22 (22.14 o posterior dentro de la rama 22) y npm 10 u 11.
Desde esta carpeta:

```sh
npm ci
```

El fichero `package-lock.json` fija las versiones de la instalación. Debe
actualizarse junto con `package.json` cuando se cambien dependencias.

## Desarrollo local

```sh
npm start
```

Abrir http://localhost:4200. La configuración activa es `angular.json`.
El proxy de desarrollo (`proxy.config.json`) envía las peticiones `/api` al
Web Gateway en https://localhost:8443. Para usar datos reales deben estar
levantados IRIS y el Web Gateway; desde la raíz del repositorio:

```sh
docker compose up -d iris webgateway
```

Las URL de los servicios se mantienen relativas a la aplicación. En producción,
Nginx sirve el frontal y reenvía `/api/` a `https://webgateway` dentro de la red
de Docker Compose. No es necesario añadir CORS ni direcciones de IRIS al código
Angular.

## Comprobaciones

```sh
npm run typecheck
npm run test:ci
npm run build
npm audit
```

Las pruebas usan Karma/Jasmine y Chrome sin interfaz. Requieren Chrome instalado;
si no se encuentra automáticamente, definir `CHROME_BIN` con la ruta del ejecutable.
Las peticiones HTTP de las pruebas se simulan: no requieren una instancia de IRIS
y no sustituyen una prueba de integración con el servidor real.

`npm test` permite ejecutar las pruebas en modo interactivo.
La comprobación de tipos impide introducir importaciones y parámetros sin uso.

## Construcción y despliegue

`npm run build` genera la versión de producción en
`dist/inquisidor-ui/browser/`.

Para reconstruir únicamente el frontal desde la raíz del repositorio:

```sh
docker compose build angular
docker compose up -d angular
```

El Dockerfile instala mediante `npm ci` sobre Node 22 y copia el resultado a
Nginx. `Dockerfile.dockerignore` excluye del contexto de construcción los módulos,
cachés y resultados locales, así como los demás servicios del repositorio.
Según `docker-compose.yml`, el frontal HTTPS está disponible en https://localhost
y el Web Gateway en https://localhost:8443.

## Dependencias

- Angular y Material se actualizan conjuntamente mediante las migraciones oficiales.
- ngx-charts utiliza una versión estable compatible con Angular 21.
- `@angular/platform-browser-dynamic` se conserva porque ngx-charts lo declara
  como dependencia par, aunque la aplicación arranca con `bootstrapApplication`.
- Se han retirado ApexCharts y ng-select: no había referencias en el frontal.
- El constructor `@angular/build` sustituye a `@angular-devkit/build-angular`,
  incluyendo las pruebas Karma, para retirar las herramientas basadas en Webpack.

La auditoría de producción (`npm audit --omit=dev`) del 1 de diciembre de 2026
no detecta vulnerabilidades. La auditoría completa conserva 10 avisos moderados en
dependencias transitivas de desarrollo de Angular CLI (`glob` y `minimatch` y su
cadena de dependencias). `npm audit fix` no los resuelve con versiones compatibles;
no se ha aplicado `--force`, que propone retroceder Angular CLI a la versión 18.
Este pendiente debe revisarse con las próximas actualizaciones del CLI.

## Adaptación responsive

La navegación pasa de lateral a superpuesta por debajo de 960 px y se cierra al
seleccionar una sección. Los formularios y las tarjetas utilizan rejillas fluidas.
Los resultados de publicadas y adjudicadas comparten `TenderResultsComponent`:
cuando el contenedor tiene menos de 896 px, se presentan como fichas con todos
los campos y un selector de ordenación. Con más espacio se muestra una tabla.
Las dos vistas comparten ordenación, tamaño de página y paginación; una nueva
búsqueda vuelve a la primera página. Las fechas e importes se muestran en español.

Las ilustraciones del inicio utilizan un marco independiente del componente
Material, con imágenes cuadradas de tamaño controlado y sin recorte. Las rutas
respetan la base de la aplicación y, si un recurso falla, se muestra un icono de
respaldo manteniendo el nombre y la acción del botón.

Los estilos compartidos de formularios y gráficos están en
`src/app/shared/styles/_layout.scss`. La directiva `ChartSizeDirective` observa el
contenedor de cada gráfico y actualiza sus dimensiones también al mover el menú;
`legendHeight` reserva espacio para las leyendas inferiores.

Las dos pantallas de análisis comparten `AnalysisChartsComponent`. El gráfico
anual utiliza ejes con importes abreviados y un máximo de cuatro marcas de año
en contenedores estrechos (ocho con más espacio). Las leyendas están fuera del
gráfico y los nombres completos se ajustan en varias líneas. Los acumulados
utilizan barras horizontales con el importe exacto y los mismos colores que las
series anuales. El desplegable «Ver importes exactos por año» permite consultar
todos los valores también mediante teclado o pantalla táctil. Los filtros
seleccionados muestran los nombres completos y un botón para quitar cada uno.

La primera revisión visual cubre 320, 768 y 1440 px, con datos ficticios para
comprobar títulos y nombres largos sin depender del contenido de IRIS. La
validación con datos reales requiere que el backend disponga de una licencia válida.
La revisión de análisis incluye seis entidades con nombres largos y quince años
de datos ficticios, además de comprobar el reajuste al abrir el menú lateral.

## Recuperación de errores de consulta

Los errores al consultar CPV muestran un mensaje en el formulario y conservan
los filtros. El interceptor de autenticación sigue gestionando las respuestas
401 y 403; los errores de datos no deben provocar una navegación al login.

La gráfica inicial tiene un límite de espera de 30 segundos y un botón para
reintentar. Las tarjetas de navegación permanecen disponibles durante la carga
y si falla la petición. El método `GetDashboardStatistics` de IRIS utiliza
parámetros numéricos individuales con `IN` y devuelve una sola serie anual.

En la instancia revisada el 10 de diciembre de 2026 faltaban el servidor externo
`Inquisidor.CPVDir` y la tabla `Inquisidor_Object.CPV`. Se restauraron con las dos
sentencias de catálogo de `iris/sql/init.sql`, enlazadas al archivo
`/iris-shared/cpv/codes.csv`. Se verificó la selección de CPV en publicadas y
adjudicadas. La consulta anual con `IN` devolvió los diez años en unos 1,6 segundos;
la petición anterior terminaba con HTTP 504. La corrección del método se importó
y compiló en el servidor, conservando el resto de la clase desplegada. La copia
previa quedó en
`/iris-shared/durable/mgr/INQUISIDOR_DATA/EndpointREST.before-dashboard-20261210.xml`.

Las mejoras de recuperación de errores de Angular requieren reconstruir el
servicio `angular` para publicarse; la reparación de IRIS ya está aplicada.
