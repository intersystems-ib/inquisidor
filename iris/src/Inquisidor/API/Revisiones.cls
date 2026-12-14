/// Human decisions, exact-source labels, optimistic locking and atomic audit.
Class Inquisidor.API.Revisiones Extends %RegisteredObject
{
ClassMethod Principal(pActor As %String) As %String
{
    if ($zstrip(pActor,"<>W")="")!($zconvert(pActor,"L")["unknownuser") { do ##class(Inquisidor.Util.Native).Error(401,"Es necesario identificarse para guardar una revisión.") }
    if $length(pActor)>200 { do ##class(Inquisidor.Util.Native).Error(400,"Identidad no válida.") }
    quit pActor
}
ClassMethod Context(pId As %String) As %DynamicObject
{
    set e=##class(Inquisidor.Object.Expediente).IdentificadorOpen(pId),a=##class(Inquisidor.Riesgo.Analisis).%OpenId(pId)
    if '$isobject(e)!('$isobject(a)) { do ##class(Inquisidor.Util.Native).Error(404,"No se ha encontrado el expediente y su evaluación.") }
    if e.Huella'=a.HuellaOrigen { do ##class(Inquisidor.Util.Native).Error(409,"La evaluación del expediente debe actualizarse.") }
    set result={"idExpediente":(pId),"titulo":(e.Titulo),"contratante":(e.Contratante),"numeroExpediente":(e.NumeroExpediente),"huellaOrigen":(a.HuellaOrigen),"versionCaracteristicas":(a.VersionCaracteristicas)}
    do result.%Set("activo",a.Activo&('e.Anulado),"boolean"),result.%Set("tieneResultados",a.NumeroResultados>0,"boolean")
    quit result
}
ClassMethod Record(pObject As %RegisteredObject) As %DynamicObject
{
    set result={"numeroEdicion":(pObject.NumeroEdicion),"comentarios":(pObject.Notas),"autor":(pObject.Autor),"fechaRevisionUTC":(pObject.FechaRevisionUTC)}
    if pObject.RequiereRevision="" { do result.%Set("requiereRevision","","null") } else { do result.%Set("requiereRevision",+pObject.RequiereRevision,"boolean") }
    quit result
}
ClassMethod Read(pId As %String, pActor As %String) As %DynamicObject
{
    if '##class(Inquisidor.Util.ImportLock).Acquire(pId) { do ##class(Inquisidor.Util.Native).Error(409,"El expediente se está actualizando.") }
    try {
        set result=..Build(pId,pActor)
        do ##class(Inquisidor.Util.ImportLock).Release(pId)
        return result
    } catch ex { do ##class(Inquisidor.Util.ImportLock).Release(pId) throw ex }
}
ClassMethod Build(pId As %String, pActor As %String) As %DynamicObject
{
    set context=..Context(pId),review=##class(Inquisidor.Riesgo.Revision).VersionOrigenOpen(pId,context.huellaOrigen,context.versionCaracteristicas),eligible=0
    if $isobject(review) {
        set context.revision=..Record(review)
        set eligible=context.activo&context.tieneResultados&(context.versionCaracteristicas="1.0")&(review.RequiereRevision'="")&(review.Autor'="")&(review.FechaRevisionUTC'="")
    } else { do context.%Set("revision","","null") }
    set risk=##class(Inquisidor.Riesgo.Evaluador).Load(pId,0)
    if $isobject(risk) { set context.riesgo=risk } else { do context.%Set("riesgo","","null") }
    if (pActor'="")&'($zconvert(pActor,"L")["unknownuser") { set context.usuarioActual=pActor } else { do context.%Set("usuarioActual","","null") }
    do context.%Set("etiquetaEntrenamiento",eligible,"boolean")
    set history=[],rs=##class(Inquisidor.Util.Native).SQL("SELECT TOP 50 ID FROM Inquisidor_Riesgo.RevisionEvento WHERE IdExpediente=? ORDER BY ID DESC",pId)
    while rs.%Next() {
        set obj=##class(Inquisidor.Riesgo.RevisionEvento).%OpenId(rs.%Get("ID")),row=..Record(obj)
        do row.%Set("mismaVersion",(obj.HuellaOrigen=context.huellaOrigen)&(obj.VersionCaracteristicas=context.versionCaracteristicas),"boolean"),history.%Push(row)
    }
    set context.historial=history,rs=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N FROM Inquisidor_Riesgo.RevisionEvento WHERE IdExpediente=?",pId)
    do rs.%Next()
    set context.historialTotal=rs.%Get("N")
    quit context
}
ClassMethod Save(p As %DynamicObject, pActor As %String) As %DynamicObject
{
    set actor=..Principal(pActor),id=##class(Inquisidor.API.Expedientes).Identifier(p),hash=p.%Get("huellaOrigen"),version=p.%Get("versionCaracteristicas"),expected=p.%Get("numeroEdicion",-1),comments=p.%Get("comentarios")
    if (p.%GetTypeOf("huellaOrigen")'="string")!(hash'?64AN)!($translate(hash,"0123456789abcdef","")'="") { do ##class(Inquisidor.Util.Native).Error(400,"Huella de origen no válida.") }
    if (p.%GetTypeOf("versionCaracteristicas")'="string")!(version="")!($length(version)>20) { do ##class(Inquisidor.Util.Native).Error(400,"Versión de características no válida.") }
    if (p.%GetTypeOf("numeroEdicion")'="number")!(expected<0)!(expected\1'=expected) { do ##class(Inquisidor.Util.Native).Error(400,"Edición de revisión no válida.") }
    set kind=p.%GetTypeOf("requiereRevision")
    if (kind'="boolean")&(kind'="null") { do ##class(Inquisidor.Util.Native).Error(400,"La decisión debe ser sí, no o pendiente.") }
    if (p.%GetTypeOf("comentarios")'="string")!($zstrip(comments,"<>W")="")!($length(comments)>8000) { do ##class(Inquisidor.Util.Native).Error(400,"Escribe un comentario de entre 1 y 8000 caracteres.") }
    if '##class(Inquisidor.Util.ImportLock).Acquire(id) { do ##class(Inquisidor.Util.Native).Error(409,"El expediente se está actualizando.") }
    set locked=0,level=$tlevel
    try {
        if '##class(Inquisidor.Riesgo.GestorML).Acquire() { do ##class(Inquisidor.Util.Native).Error(409,"El modelo se está actualizando. Vuelve a intentarlo.") }
        set locked=1
        tstart
        set context=..Context(id)
        if 'context.activo!(context.huellaOrigen'=hash)!(context.versionCaracteristicas'=version) { do ##class(Inquisidor.Util.Native).Error(409,"El expediente ha cambiado o está dado de baja. Recarga sus datos.") }
        set review=##class(Inquisidor.Riesgo.Revision).VersionOrigenOpen(id,hash,version)
        set edition=$select($isobject(review):+review.NumeroEdicion,1:0)
        if expected'=edition { do ##class(Inquisidor.Util.Native).Error(409,"Ya existe una edición más reciente. Recarga la revisión.") }
        if '$isobject(review) { set review=##class(Inquisidor.Riesgo.Revision).%New(),review.IdExpediente=id,review.HuellaOrigen=hash,review.VersionCaracteristicas=version }
        set review.NumeroEdicion=edition+1,review.RequiereRevision=p.%Get("requiereRevision"),review.Autor=actor,review.FechaRevisionUTC=##class(Inquisidor.Util.Native).Now(),review.Notas=$zstrip(comments,"<>W")
        do ##class(Inquisidor.Util.Native).Save(review)
        set event=##class(Inquisidor.Riesgo.RevisionEvento).%New(),event.IdRevision=review.%Id(),event.IdExpediente=id,event.HuellaOrigen=hash,event.VersionCaracteristicas=version,event.NumeroEdicion=review.NumeroEdicion,event.RequiereRevision=review.RequiereRevision,event.Autor=actor,event.FechaRevisionUTC=review.FechaRevisionUTC,event.Notas=review.Notas
        do ##class(Inquisidor.Util.Native).Save(event),##class(Inquisidor.Riesgo.GestorML).InvalidateReview(review.%Id(),actor)
        set result=..Build(id,actor)
        tcommit
        do ##class(Inquisidor.Riesgo.GestorML).Release(),##class(Inquisidor.Util.ImportLock).Release(id)
        return result
    } catch ex {
        if $tlevel>level { trollback 1 }
        if locked { do ##class(Inquisidor.Riesgo.GestorML).Release() }
        do ##class(Inquisidor.Util.ImportLock).Release(id)
        throw ex
    }
}
ClassMethod Queue(p As %DynamicObject) As %DynamicObject
{
    set status=p.%Get("estado","pendiente"),text=p.%Get("texto"),minimum=p.%Get("prioridadMinima",0),page=p.%Get("pagina",0),size=p.%Get("tamanoPagina",25)
    if '$listfind($listbuild("pendiente","si","no","todas"),status) { do ##class(Inquisidor.Util.Native).Error(400,"Estado de revisión no válido.") }
    if $isobject(text)!($length(text)>2000) { do ##class(Inquisidor.Util.Native).Error(400,"Texto no válido.") }
    for name="prioridadMinima","pagina","tamanoPagina" {
        if p.%IsDefined(name),p.%GetTypeOf(name)'="number" { do ##class(Inquisidor.Util.Native).Error(400,"Paginación o prioridad no válida.") }
    }
    if (minimum<0)!(minimum>100)!(minimum\1'=minimum)!(page<0)!(page>1000000)!(page\1'=page)!('$listfind($listbuild(10,25,50),size)) { do ##class(Inquisidor.Util.Native).Error(400,"Paginación o prioridad no válida.") }
    set source=" FROM Inquisidor_Riesgo.Analisis A JOIN Inquisidor_Object.Expediente E ON E.IdLicitacion=A.IdExpediente AND E.Huella=A.HuellaOrigen LEFT JOIN Inquisidor_Riesgo.Revision R ON R.IdExpediente=A.IdExpediente AND R.HuellaOrigen=A.HuellaOrigen AND R.VersionCaracteristicas=A.VersionCaracteristicas WHERE E.Anulado=0 AND A.Activo=1 AND A.IndicadoresActivados>0 AND A.Puntuacion>=?",args=0
    do ##class(Inquisidor.API.Expedientes).Bind(.args,minimum)
    if status="pendiente" { set source=source_" AND R.RequiereRevision IS NULL" }
    elseif (status="si")!(status="no") { set source=source_" AND R.RequiereRevision=?" do ##class(Inquisidor.API.Expedientes).Bind(.args,status="si") }
    if text'="" {
        set source=source_" AND (UPPER(E.Titulo) LIKE UPPER(?) ESCAPE '!' OR UPPER(E.Contratante) LIKE UPPER(?) ESCAPE '!')",pattern=##class(Inquisidor.Util.Native).Pattern(text)
        do ##class(Inquisidor.API.Expedientes).Bind(.args,pattern),##class(Inquisidor.API.Expedientes).Bind(.args,pattern)
    }
    set rs=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N"_source,args...)
    do rs.%Next()
    set total=rs.%Get("N"),last=$select(total>0:(total-1)\size,1:0)
    if page>last { set page=last }
    set sql="SELECT * FROM (SELECT ROW_NUMBER() OVER (ORDER BY A.Puntuacion DESC,E.ActualizadoUTC DESC,E.IdLicitacion) AS Posicion,E.IdLicitacion,E.Titulo,E.Contratante,E.NumeroExpediente,R.RequiereRevision,R.Autor,R.FechaRevisionUTC"_source_") Q WHERE Posicion BETWEEN ? AND ? ORDER BY Posicion"
    do ##class(Inquisidor.API.Expedientes).Bind(.args,(page*size)+1),##class(Inquisidor.API.Expedientes).Bind(.args,(page+1)*size)
    set rs=##class(Inquisidor.Util.Native).SQL(sql,args...),items=[]
    while rs.%Next() {
        set id=rs.%Get("IdLicitacion"),row={"idExpediente":(id),"titulo":(rs.%Get("Titulo")),"contratante":(rs.%Get("Contratante")),"numeroExpediente":(rs.%Get("NumeroExpediente")),"riesgo":(##class(Inquisidor.Riesgo.Evaluador).Summary(id)),"autor":(rs.%Get("Autor")),"fechaRevisionUTC":(rs.%Get("FechaRevisionUTC"))},decision=rs.%Get("RequiereRevision")
        if decision="" { do row.%Set("requiereRevision","","null") } else { do row.%Set("requiereRevision",+decision,"boolean") }
        do items.%Push(row)
    }
    quit {"items":(items),"total":(total),"pagina":(page),"tamanoPagina":(size)}
}
}
