/// Native lifecycle used exclusively by the interoperability hosts.
Class Inquisidor.Riesgo.GestorML Extends %RegisteredObject
{
ClassMethod Acquire() As %Boolean
{
    lock +^InquisidorMLControl:10
    quit $test
}
ClassMethod Release()
{
    lock -^InquisidorMLControl
}
ClassMethod Now() As %String
{
    quit $translate($zdatetime($ztimestamp,3,1)," ","T")_"Z"
}
ClassMethod Seconds() As %BigInt
{
    quit $piece($h,",")*86400+$piece($h,",",2)
}
ClassMethod Disabled() As %Boolean
{
    quit $system.Util.GetEnviron("INQUISIDOR_RISK_ML_DISABLED")="1"
}
ClassMethod SQL(pSQL As %String, pArgs...) As %SQL.StatementResult
{
    set stmt=##class(%SQL.Statement).%New()
    $$$ThrowOnError(stmt.%Prepare(pSQL))
    set rs=stmt.%Execute(pArgs...)
    if rs.%SQLCODE<0 { $$$ThrowStatus($SYSTEM.Status.Error(5001,rs.%Message)) }
    quit rs
}
ClassMethod Open(pId As %String) As Inquisidor.Riesgo.EjecucionML
{
    if (pId'?32AN)!($length($translate(pId,"0123456789abcdef",""))>0) { do ##class(Inquisidor.Riesgo.ServicioML).Reject(400,"Identificador de ejecución no válido.") }
    set obj=##class(Inquisidor.Riesgo.EjecucionML).%OpenId(pId)
    if '$isobject(obj) { do ##class(Inquisidor.Riesgo.ServicioML).Reject(404,"No se ha encontrado esa ejecución.") }
    quit obj
}
ClassMethod Config() As %DynamicObject
{
    set obj=##class(Inquisidor.Riesgo.ConfiguracionML).%OpenId("principal")
    if '$isobject(obj) { quit {"idActiva":null,"numeroEdicion":0} }
    quit {"idActiva":(obj.IdActiva),"numeroEdicion":(obj.NumeroEdicion)}
}
ClassMethod SetConfig(pId As %String, pActor As %String)
{
    set cfg=..Config(),obj=##class(Inquisidor.Riesgo.ConfiguracionML).%OpenId("principal")
    if '$isobject(obj) { set obj=##class(Inquisidor.Riesgo.ConfiguracionML).%New(),obj.Clave="principal" }
    set obj.IdActiva=pId,obj.NumeroEdicion=cfg.numeroEdicion+1,obj.Autor=pActor,obj.FechaUTC=..Now()
    $$$ThrowOnError(obj.%Save())
}
ClassMethod CheckEdition(p As %DynamicObject)
{
    set cfg=..Config()
    if (p.%GetTypeOf("numeroEdicion")'="number")!(p.%Get("numeroEdicion",-1)'=cfg.numeroEdicion) { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,"La configuración ha cambiado. Actualiza el estado.") }
}
ClassMethod Event(pAction As %String, pActor As %String, pId As %String = "", pDetail As %String = "")
{
    set obj=##class(Inquisidor.Riesgo.EventoML).%New(),obj.Accion=pAction,obj.Autor=pActor,obj.IdEjecucion=pId,obj.FechaUTC=..Now(),obj.Detalle=$extract(pDetail,1,1900)
    $$$ThrowOnError(obj.%Save())
}
ClassMethod Available() As %DynamicObject
{
    try {
        set rs=..SQL("SELECT COUNT(*) FROM INFORMATION_SCHEMA.ML_MODELS")
        return {"disponible":true,"detalle":"Catálogo accesible. El proveedor, la licencia y los permisos se comprueban al entrenar desde la producción."}
    } catch ex {
        return {"disponible":false,"detalle":"IntegratedML no está disponible o faltan permisos en esta instancia."}
    }
}
ClassMethod Start(pActor As %String) As %DynamicObject
{
    if ..Disabled() { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,"IntegratedML está deshabilitado en el servidor.") }
    set rs=..SQL("SELECT COUNT(*) AS N FROM Inquisidor_Riesgo.EjecucionML WHERE Estado IN ('en_cola','entrenando','validando')")
    do rs.%Next()
    if rs.%Get("N") { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,"Ya hay un entrenamiento en curso.") }
    set data=##class(Inquisidor.Riesgo.DatosML).Prepare(.rows)
    if 'data.apto { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,data.motivos.%ToJSON()) }
    set available=..Available()
    if 'available.disponible { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,available.detalle) }
    set id=$zconvert($translate($system.Util.CreateGUID(),"-{}",""),"L"),run=##class(Inquisidor.Riesgo.EjecucionML).%New()
    set run.IdEjecucion=id,run.Estado="en_cola",run.Autor=pActor,run.CreadoUTC=..Now(),run.ActualizadoUTC=run.CreadoUTC,run.InicioSegundos=..Seconds()
    set run.Modelo="Riesgo_"_id,run.Entrenado="Entrenado_"_id,run.Validacion="Validacion_"_id,run.VersionCaracteristicas="1.0",run.VersionPolitica="1.0"
    set report={"datos":(data),"politica":(##class(Inquisidor.Riesgo.DatosML).Policy()),"metricas":null,"metricasNativas":[]}
    tstart
    set run.Informe=##class(%Stream.GlobalCharacter).%New()
    do report.%ToJSON(run.Informe)
    $$$ThrowOnError(run.%Save())
    do ##class(Inquisidor.Riesgo.DatosML).Freeze(id,rows)
    set run.HuellaDatos=##class(Inquisidor.Riesgo.DatosML).Digest(id)
    $$$ThrowOnError(run.%Save())
    do ..Event("entrenamiento_solicitado",pActor,id)
    tcommit
    quit {"id":(id)}
}
ClassMethod Run(pId As %String) As %Status
{
    set locked=0
    try {
        if '..Acquire() { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Modelo ocupado")) }
        set locked=1,run=..Open(pId)
        if run.Estado'="en_cola" { do ..Release() return $$$OK }
        set run.Estado="entrenando",run.Proceso=$job,run.ActualizadoUTC=..Now()
        $$$ThrowOnError(run.%Save())
        do ..Release()
        set locked=0,fields=##class(Inquisidor.Riesgo.DatosML).Features()
        for i=1:1:2 {
            set suffix=$select(i=1:"Train",1:"Valid"),split=$select(i=1:"entrenamiento",1:"validacion")
            // String class codes preserve 0/1 semantics without NumPy integer proxies in SQL.
            do ..SQL("CREATE OR REPLACE VIEW Inquisidor_Riesgo.ML"_suffix_pId_" AS SELECT "_fields_",CAST(RequiereRevision AS VARCHAR(1)) AS RequiereRevision FROM Inquisidor_Riesgo.MuestraML WHERE IdEjecucion='"_pId_"' AND Conjunto='"_split_"'")
        }
        do ..SQL("CREATE MODEL "_run.Modelo_" PREDICTING (RequiereRevision VARCHAR(1)) FROM Inquisidor_Riesgo.MLTrain"_pId)
        // Select the local provider in this operation's process, independently of portal defaults.
        do ..SQL("SET ML CONFIGURATION %AutoML")
        do ..SQL("TRAIN MODEL "_run.Modelo_" AS "_run.Entrenado_" NOT DEFAULT")
        set run.Estado="validando",run.ActualizadoUTC=..Now()
        $$$ThrowOnError(run.%Save())
        set values=##class(Inquisidor.Riesgo.MetricasML).Validate(run,.native),report={}.%FromJSON(run.Informe)
        set report.metricas=values,report.metricasNativas=native
        set run.Informe=##class(%Stream.GlobalCharacter).%New()
        do report.%ToJSON(run.Informe)
        set run.Estado="completado",run.ActualizadoUTC=..Now()
        $$$ThrowOnError(run.%Save())
        do ..Event("validacion_finalizada",run.Autor,pId)
        return $$$OK
    } catch ex {
        if locked { do ..Release() }
        do ..Fail(pId,ex.DisplayString())
        return ex.AsStatus()
    }
}
ClassMethod Fail(pId As %String, pDetail As %String)
{
    set run=..Open(pId),run.Estado="error",run.ActualizadoUTC=..Now(),run.Error="No se pudo completar la ejecución. Consulta la traza de ML_Motor en la producción para comprobar proveedor, licencia y permisos."
    $$$ThrowOnError(run.%Save())
    do ..Event("error_ejecucion","IRIS",pId,pDetail)
}
ClassMethod Reasons(pRun As Inquisidor.Riesgo.EjecucionML, pCheckArtifact As %Boolean = 1) As %DynamicArray
{
    set reasons=[]
    if pRun.Estado'="completado" { do reasons.%Push("La ejecución no ha finalizado correctamente.") quit reasons }
    if (pRun.VersionCaracteristicas'="1.0")!(pRun.VersionPolitica'="1.0") { do reasons.%Push("La versión de características o de criterios ha cambiado.") }
    set report={}.%FromJSON(pRun.Informe),data=##class(Inquisidor.Riesgo.DatosML).Gates(report.datos)
    for i=0:1:data.%Size()-1 { do reasons.%Push(data.%Get(i)) }
    set m=$select($isobject(report.metricas):report.metricas,1:{}),quality=##class(Inquisidor.Riesgo.MetricasML).Gates(m)
    for i=0:1:quality.%Size()-1 { do reasons.%Push(quality.%Get(i)) }
    if 'report.metricasNativas.%Size() { do reasons.%Push("Falta el informe nativo de validación.") }
    set nativeReasons=##class(Inquisidor.Riesgo.MetricasML).NativeGates(report.metricasNativas,report.datos.validacion.total)
    for i=0:1:nativeReasons.%Size()-1 { do reasons.%Push(nativeReasons.%Get(i)) }
    if ##class(Inquisidor.Riesgo.DatosML).Digest(pRun.IdEjecucion)'=pRun.HuellaDatos { do reasons.%Push("El conjunto congelado ha cambiado.") }
    if ##class(Inquisidor.Riesgo.DatosML).Changed(pRun.IdEjecucion) { do reasons.%Push("Se han corregido o retirado etiquetas de esta ejecución.") }
    if pCheckArtifact {
        try {
            set rs=..SQL("SELECT COUNT(*) AS N FROM INFORMATION_SCHEMA.ML_TRAINED_MODELS WHERE MODEL_NAME=? AND TRAINED_MODEL_NAME=?",pRun.Modelo,pRun.Entrenado)
            do rs.%Next()
            if 'rs.%Get("N") { do reasons.%Push("La versión entrenada no está disponible en IntegratedML.") }
        } catch ex { do reasons.%Push("No se ha podido comprobar el artefacto de IntegratedML.") }
    }
    if ..Disabled() { do reasons.%Push("La inferencia está deshabilitada en el servidor.") }
    quit reasons
}
ClassMethod Activate(p As %DynamicObject, pActor As %String) As %DynamicObject
{
    do ..CheckEdition(p)
    set run=..Open(p.%Get("id")),reasons=..Reasons(run)
    if reasons.%Size() { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,reasons.%ToJSON()) }
    tstart
    do ..SetConfig(run.IdEjecucion,pActor),..Event("activado",pActor,run.IdEjecucion)
    tcommit
    quit {"activado":(run.IdEjecucion)}
}
/// Caller holds the same control lock and transaction as the human review update.
ClassMethod InvalidateReview(pReviewId As %Integer, pActor As %String)
{
    set cfg=..Config()
    if cfg.idActiva="" { quit }
    set rs=..SQL("SELECT COUNT(*) AS N FROM Inquisidor_Riesgo.MuestraML WHERE IdEjecucion=? AND IdRevision=?",cfg.idActiva,pReviewId)
    do rs.%Next()
    if rs.%Get("N") { do ..SetConfig("",pActor),..Event("etiqueta_modificada",pActor,cfg.idActiva) }
}
ClassMethod Recoverable(pRun As Inquisidor.Riesgo.EjecucionML) As %Boolean
{
    quit ((",en_cola,entrenando,validando,"[(","_pRun.Estado_",")))&((..Seconds()-pRun.InicioSegundos)>60)&('$data(^$JOB(+pRun.Proceso)))
}
ClassMethod Serialize(pRun As Inquisidor.Riesgo.EjecucionML) As %DynamicObject
{
    set reasons=..Reasons(pRun)
    set result={"id":(pRun.IdEjecucion),"estado":(pRun.Estado),"autor":(pRun.Autor),"creadoUTC":(pRun.CreadoUTC),"actualizadoUTC":(pRun.ActualizadoUTC),"modelo":(pRun.Modelo),"entrenado":(pRun.Entrenado),"versionCaracteristicas":(pRun.VersionCaracteristicas),"versionPolitica":(pRun.VersionPolitica),"informe":({}.%FromJSON(pRun.Informe)),"error":(pRun.Error),"motivosBloqueo":(reasons)}
    do result.%Set("aptoActivacion",reasons.%Size()=0,"boolean"),result.%Set("puedeRecuperar",..Recoverable(pRun),"boolean")
    quit result
}
ClassMethod Status(pActor As %String, pIncludeData As %Boolean = 1) As %DynamicObject
{
    set cfg=..Config(),runs=[],active="",audit=[],rs=..SQL("SELECT TOP 20 IdEjecucion FROM Inquisidor_Riesgo.EjecucionML ORDER BY CreadoUTC DESC,IdEjecucion DESC")
    while rs.%Next() {
        set run=..Serialize(..Open(rs.%Get("IdEjecucion")))
        do runs.%Push(run)
        if run.id=cfg.idActiva { set active=run }
    }
    if (cfg.idActiva'="")&('$isobject(active)) { set active=..Serialize(..Open(cfg.idActiva)) }
    set data=""
    if pIncludeData { set data=##class(Inquisidor.Riesgo.DatosML).Prepare(.rows) }
    set rs=..SQL("SELECT TOP 20 Accion,Autor,FechaUTC,IdEjecucion FROM Inquisidor_Riesgo.EventoML ORDER BY ID DESC")
    while rs.%Next() { do audit.%Push({"accion":(rs.%Get("Accion")),"autor":(rs.%Get("Autor")),"fechaUTC":(rs.%Get("FechaUTC")),"idEjecucion":(rs.%Get("IdEjecucion"))}) }
    set result={"puedeGestionar":(##class(Inquisidor.Riesgo.ServicioML).Admin(pActor)),"motor":(..Available()),"deshabilitado":(..Disabled()),"configuracion":(cfg),"ejecuciones":(runs),"politica":(##class(Inquisidor.Riesgo.DatosML).Policy()),"versionPolitica":"1.0","auditoria":(audit)}
    do result.%Set("puedeGestionar",##class(Inquisidor.Riesgo.ServicioML).Admin(pActor),"boolean"),result.%Set("deshabilitado",..Disabled(),"boolean")
    if $isobject(active) { set result.activa=active } else { do result.%Set("activa","","null") }
    if $isobject(data) { set result.datos=data } else { do result.%Set("datos","","null") }
    quit result
}
ClassMethod Predict(p As %DynamicObject) As %DynamicObject
{
    set result={"estado":"no_configurado","modelo":null,"probabilidad":null,"requiereRevision":null}
    try {
        set cfg=..Config()
        if (cfg.idActiva="")!(..Disabled()) { return result }
        if p.%Get("version")'="1.0" { set result.estado="configuracion_invalida" return result }
        set run=..Open(cfg.idActiva),reasons=..Reasons(run)
        if reasons.%Size() { set result.estado="no_disponible" return result }
        if (run.Modelo'=("Riesgo_"_run.IdEjecucion))!(run.Entrenado'=("Entrenado_"_run.IdEjecucion)) { return result }
        set rs=..SQL("SELECT PREDICT("_run.Modelo_" USE "_run.Entrenado_") AS Y,PROBABILITY("_run.Modelo_" USE "_run.Entrenado_" FOR '0') AS ProbNo,PROBABILITY("_run.Modelo_" USE "_run.Entrenado_" FOR '1') AS P FROM Inquisidor_Riesgo.Analisis WHERE IdExpediente=? AND HuellaOrigen=? AND VersionCaracteristicas=? AND Activo=1 AND NumeroResultados>0",p.id,p.huella,p.version)
        if 'rs.%Next() { set result.estado="no_aplica" return result }
        set prob=##class(Inquisidor.Riesgo.MetricasML).ProbabilityValue(rs.%Get("P")),label=##class(Inquisidor.Riesgo.MetricasML).BinaryValue(rs.%Get("Y"))
        if label'=##class(Inquisidor.Riesgo.MetricasML).ClassFromProbabilities(prob,rs.%Get("ProbNo")) { set result.estado="no_disponible" return result }
        if ('$isvalidnum(prob))!(prob="")!(prob<0)!(prob>1)!((label'=0)&(label'=1)) { set result.estado="no_disponible" return result }
        set result={"estado":"disponible","modelo":(run.Modelo),"versionModelo":(run.Entrenado),"versionCaracteristicas":"1.0","probabilidad":(+prob)}
        do result.%Set("requiereRevision",label=1,"boolean")
        return result
    } catch ex { set result.estado="no_disponible" return result }
}
}
