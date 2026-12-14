/// Native API. Actor comes from the authenticated REST process, never the body.
Class Inquisidor.API.Expedientes Extends %RegisteredObject
{

ClassMethod Dispatch(pAction As %String, pPayload As %String, pActor As %String = "") As %String
{
    set stream=..DispatchStream(pAction,pPayload,pActor)
    if stream.Size>3640000 { do ##class(Inquisidor.Util.Native).Error(400,"Utiliza la respuesta en stream para este volumen de datos.") }
    quit stream.Read(stream.Size)
}

/// A stream avoids the ObjectScript string limit on large search responses.
ClassMethod DispatchStream(pAction As %String, pPayload As %String, pActor As %String = "") As %Stream.TmpCharacter
{
    try { set request={}.%FromJSON(pPayload) } catch ex { return ##class(Inquisidor.Util.Native).Stream({"status":400,"body":{"error":"Petición JSON no válida."}}) }
    try {
        if 'request.%IsA("%Library.DynamicObject") { do ##class(Inquisidor.Util.Native).Error(400,"Se esperaba un objeto JSON.") }
        set status=200
        if pAction="detail" {
            set id=..Identifier(request),body=..Detail(id)
            if '$isobject(body) { set status=404,body={"error":"No se ha encontrado el expediente."} }
        } elseif (pAction="published")!(pAction="awarded") { set body=..Search(request.%Get("filtros",{}),pAction) }
        elseif (pAction="winners")!(pAction="contractors")!(pAction="cpvs") {
            if request.%IsDefined("filter"),request.%GetTypeOf("filter")'="string" { do ##class(Inquisidor.Util.Native).Error(400,"Texto de búsqueda no válido.") }
            set body=..Lookup(pAction,request.%Get("filter"))
        }
        elseif (pAction="dashboard")!(pAction="years")!(pAction="statistics")!(pAction="statisticsContractors") { set body=..Statistics(pAction,request.%Get("filtros",{})) }
        elseif pAction="reviewQueue" { set body=##class(Inquisidor.API.Revisiones).Queue(request) }
        elseif pAction="reviewDetail" { set body=##class(Inquisidor.API.Revisiones).Read(..Identifier(request),pActor) }
        elseif pAction="saveReview" { set body=##class(Inquisidor.API.Revisiones).Save(request,pActor) }
        else { do ##class(Inquisidor.Util.Native).Error(400,"Operación no válida.") }
        return ##class(Inquisidor.Util.Native).Stream({"status":(status),"body":(body)})
    } catch ex {
        set status=+ex.Code
        if (status<400)!(status>499) { set status=500 }
        if status=500 { do ##class(Ens.Util.Log).LogError("Inquisidor.API.Expedientes","DispatchStream",ex.DisplayString()) }
        set message=$select(status=500:"No se ha podido completar la consulta.",1:ex.Name)
        return ##class(Inquisidor.Util.Native).Stream({"status":(status),"body":{"error":(message)}})
    }
}

ClassMethod Identifier(p As %DynamicObject) As %String
{
    if (p.%GetTypeOf("id")'="string")!(p.%Get("id")="")!($length(p.%Get("id"))>200) { do ##class(Inquisidor.Util.Native).Error(400,"Identificador de expediente no válido.") }
    quit p.id
}
ClassMethod Detail(pId As %String, pPrediction As %Boolean = 1) As %DynamicObject
{
    set rows=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.Expediente","IdLicitacion=?","",pId)
    if 'rows.%Size() { quit "" }
    set e=rows.%Get(0),lots=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.Lote","IdExpediente=?","Orden",pId),results=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.ResultadoAdjudicacion","IdExpediente=?","Orden",pId)
    for i=0:1:results.%Size()-1 {
        set r=results.%Get(i),r.Adjudicatarios=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.Adjudicatario","IdExpediente=? AND ClaveResultado=?","Orden",pId,r.Clave),budget=""
        do r.%Set("VariacionPresupuestoPorcentaje","","null")
        if r.ClaveLote'="" {
            for j=0:1:lots.%Size()-1 { set lot=lots.%Get(j) if lot.Clave=r.ClaveLote { set budget=lot quit } }
        } elseif (lots.%Size()=0)&(r.IdLote="") { set budget=e }
        if $isobject(budget),r.Moneda'="",r.Moneda=budget.Moneda {
            set amount="",base=""
            if (r.%GetTypeOf("ImporteGanadorSinImpuestos")'="null")&(budget.%GetTypeOf("ImporteTotalSinImpuestos")'="null") { set amount=r.ImporteGanadorSinImpuestos,base=budget.ImporteTotalSinImpuestos }
            elseif (r.%GetTypeOf("ImporteGanador")'="null")&(budget.%GetTypeOf("ImporteTotal")'="null") { set amount=r.ImporteGanador,base=budget.ImporteTotal }
            if (base'="")&(base>0)&(amount'="") { set r.VariacionPresupuestoPorcentaje=((amount/base)-1)*100 }
        }
    }
    set versions=##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.VersionExpediente","IdExpediente=?","ActualizadoUTC DESC",pId)
    for i=0:1:versions.%Size()-1 { do versions.%Get(i).%Remove("ArchivoOrigen") }
    set body={"expediente":(e),"lotes":(lots),"resultados":(results),"cpvs":(##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.CodigoCPV","IdExpediente=?","Orden",pId)),"publicaciones":(##class(Inquisidor.Util.Native).Rows("Inquisidor.Object.Publicacion","IdExpediente=?","Orden",pId)),"versiones":(versions)}
    set risk=##class(Inquisidor.Riesgo.Evaluador).Load(pId,pPrediction)
    if $isobject(risk) { set body.riesgo=risk } else { do body.%Set("riesgo","","null") }
    quit body
}
ClassMethod Bind(ByRef pArgs, pValue)
{
    set pArgs=$get(pArgs)+1,pArgs(pArgs)=pValue
}
ClassMethod Filter(p As %DynamicObject, ByRef pArgs) As %String
{
    if '$isobject(p) { do ##class(Inquisidor.Util.Native).Error(400,"Filtros no válidos.") }
    set where="E.Anulado=0",text=p.%Get("titulo")
    if p.%IsDefined("titulo"),p.%GetTypeOf("titulo")'="string",p.%GetTypeOf("titulo")'="null" { do ##class(Inquisidor.Util.Native).Error(400,"Título no válido.") }
    if $length(text)>2000 { do ##class(Inquisidor.Util.Native).Error(400,"Texto de búsqueda demasiado largo.") }
    if text'="" { set where=where_" AND UPPER(E.Titulo) LIKE UPPER(?) ESCAPE '!'" do ..Bind(.pArgs,##class(Inquisidor.Util.Native).Pattern(text)) }
    for name="empresas","cpvs","contratantes" {
        set values=p.%Get(name,[])
        if '$isobject(values) { do ##class(Inquisidor.Util.Native).Error(400,"Se esperaba una lista en "_name) }
        if 'values.%IsA("%Library.DynamicArray")!(values.%Size()>100) { do ##class(Inquisidor.Util.Native).Error(400,"Lista de filtros no válida.") }
        if 'values.%Size() { continue }
        set fragment=""
        for i=0:1:values.%Size()-1 {
            set value=values.%Get(i)
            if name="contratantes" {
                if values.%GetTypeOf(i)'="string" { do ##class(Inquisidor.Util.Native).Error(400,"Contratante no válido.") }
                set condition="E.Contratante=?"
            } else {
                if '$isobject(value) { do ##class(Inquisidor.Util.Native).Error(400,"Filtro no válido.") }
                if name="empresas" { set value=value.%Get("NIF"),condition="EXISTS (SELECT 1 FROM Inquisidor_Object.Adjudicatario W WHERE W.IdExpediente=E.IdLicitacion AND W.NIF=?)" }
                else { set value=value.%Get("Code"),condition="EXISTS (SELECT 1 FROM Inquisidor_Object.CodigoCPV C WHERE C.IdExpediente=E.IdLicitacion AND C.Codigo LIKE ? ESCAPE '!')" }
            }
            if (value="")!($length(value)>32000) { do ##class(Inquisidor.Util.Native).Error(400,"Valor de filtro no válido.") }
            set fragment=fragment_$select(i:" OR ",1:"")_condition
            if name="cpvs" { set value=$replace($replace($replace(value,"!","!!"),"%","!%"),"_","!_")_"%" }
            do ..Bind(.pArgs,value)
        }
        set where=where_" AND ("_fragment_")"
    }
    quit where
}
ClassMethod Search(pFilters As %DynamicObject, pAction As %String) As %DynamicArray
{
    set args=0,where=..Filter(pFilters,.args)
    if pAction="published" { set where=where_" AND E.Estado='PUB'" } else { set where=where_" AND EXISTS (SELECT 1 FROM Inquisidor_Object.ResultadoAdjudicacion R WHERE R.IdExpediente=E.IdLicitacion)" }
    set rs=##class(Inquisidor.Util.Native).SQL("SELECT E.IdLicitacion,E.Titulo,E.URL,E.Contratante,E.NumeroExpediente,E.Estado,E.Moneda,E.ImporteTotalSinImpuestos,E.FechaLimite,E.ActualizadoUTC FROM Inquisidor_Object.Expediente E WHERE "_where_" ORDER BY E.ActualizadoUTC DESC,E.IdLicitacion",args...),items=[]
    while rs.%Next() {
        set id=rs.%Get("IdLicitacion"),row={"idExpediente":(id),"titulo":(rs.%Get("Titulo")),"URL":(rs.%Get("URL")),"contratante":(rs.%Get("Contratante")),"numeroExpediente":(rs.%Get("NumeroExpediente")),"estado":(rs.%Get("Estado")),"actualizado":(rs.%Get("ActualizadoUTC")),"fechalimite":(rs.%Get("FechaLimite"))}
        set counts=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N FROM Inquisidor_Object.Lote WHERE IdExpediente=?",id)
        do counts.%Next()
        set row.numLotes=counts.%Get("N")
        set totals=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N,COUNT(ImporteGanador) AS Importes,COUNT(Moneda) AS Monedas,COUNT(DISTINCT Moneda) AS Divisas,MIN(Moneda) AS Moneda,CAST(SUM(ImporteGanador) AS VARCHAR) AS Importe,MAX(FechaAdjudicacion) AS Fecha FROM Inquisidor_Object.ResultadoAdjudicacion WHERE IdExpediente=?",id)
        do totals.%Next()
        set row.numResultados=totals.%Get("N"),row.fecha=totals.%Get("Fecha")
        if pAction="published" {
            if rs.%Get("ImporteTotalSinImpuestos")="" { do row.%Set("importe","","null") } else { do row.%Set("importe",rs.%Get("ImporteTotalSinImpuestos"),"string") }
            set row.moneda=rs.%Get("Moneda")
        } elseif (row.numResultados=totals.%Get("Importes"))&(row.numResultados=totals.%Get("Monedas"))&(totals.%Get("Divisas")=1) {
            do row.%Set("importe",totals.%Get("Importe"),"string")
            set row.moneda=totals.%Get("Moneda")
        } else { do row.%Set("importe","","null"),row.%Set("moneda","","null") }
        set winners=##class(Inquisidor.Util.Native).SQL("SELECT DISTINCT Nombre FROM Inquisidor_Object.Adjudicatario WHERE IdExpediente=? ORDER BY Nombre",id),names=""
        while winners.%Next() { set names=names_$select(names="":"",1:"; ")_winners.%Get("Nombre") }
        set row.ganador=names,risk=##class(Inquisidor.Riesgo.Evaluador).Summary(id)
        if $isobject(risk) { set row.riesgo=risk } else { do row.%Set("riesgo","","null") }
        do items.%Push(row)
    }
    quit items
}
ClassMethod Lookup(pAction As %String, pText As %String) As %DynamicArray
{
    if $length(pText)>2000 { do ##class(Inquisidor.Util.Native).Error(400,"Texto de búsqueda demasiado largo.") }
    set pattern=##class(Inquisidor.Util.Native).Pattern(pText),items=[]
    if pAction="cpvs" {
        if ($length(pText)>8)!($translate(pText,"0123456789","")'="") { do ##class(Inquisidor.Util.Native).Error(400,"El prefijo CPV debe contener hasta ocho dígitos.") }
        set rs=##class(Inquisidor.Util.Native).SQL("SELECT code,description FROM Inquisidor_Object.CPV WHERE code LIKE ? ORDER BY code",pText_"%")
        while rs.%Next() {
            set item={}
            do item.%Set("Code",rs.%Get("code"),"string"),item.%Set("Description",rs.%Get("description"),"string"),items.%Push(item)
        }
        if rs.%SQLCODE<0 { $$$ThrowStatus($SYSTEM.Status.Error(5001,rs.%Message)) }
    } elseif pAction="winners" {
        set rs=##class(Inquisidor.Util.Native).SQL("SELECT A.NIF,MIN(A.Nombre) AS Nombre FROM Inquisidor_Object.Adjudicatario A JOIN Inquisidor_Object.Expediente E ON E.IdLicitacion=A.IdExpediente WHERE E.Anulado=0 AND A.NIF IS NOT NULL AND UPPER(A.Nombre) LIKE UPPER(?) ESCAPE '!' GROUP BY A.NIF ORDER BY Nombre",pattern)
        while rs.%Next() { do items.%Push({"NIF":(rs.%Get("NIF")),"Name":(rs.%Get("Nombre"))}) }
    } else {
        set rs=##class(Inquisidor.Util.Native).SQL("SELECT DISTINCT Contratante FROM Inquisidor_Object.Expediente WHERE Anulado=0 AND UPPER(Contratante) LIKE UPPER(?) ESCAPE '!' ORDER BY Contratante",pattern)
        while rs.%Next() { do items.%Push(rs.%Get("Contratante")) }
    }
    quit items
}
ClassMethod Statistics(pAction As %String, pFilters) As %DynamicAbstractObject
{
    set base=" FROM Inquisidor_Object.ResultadoAdjudicacion R JOIN Inquisidor_Object.Expediente E ON E.IdLicitacion=R.IdExpediente WHERE E.Anulado=0 AND R.Moneda='EUR' AND R.ImporteGanador IS NOT NULL AND R.FechaAdjudicacion IS NOT NULL AND EXISTS (SELECT 1 FROM Inquisidor_Object.Adjudicatario W WHERE W.IdExpediente=R.IdExpediente AND W.ClaveResultado=R.Clave)"
    if pAction="years" {
        set years=[],rs=##class(Inquisidor.Util.Native).SQL("SELECT DISTINCT SUBSTRING(R.FechaAdjudicacion,1,4) AS Anyo"_base_" ORDER BY Anyo")
        while rs.%Next() { if rs.%Get("Anyo")?4N { do years.%Push({"Anyo":(+rs.%Get("Anyo"))}) } }
        quit years
    }
    if pAction="dashboard" { set years=pFilters,selected=["Total"] } else {
        if '$isobject(pFilters) { do ##class(Inquisidor.Util.Native).Error(400,"Filtros no válidos.") }
        set years=pFilters.%Get("anios",[]),selected=pFilters.%Get($select(pAction="statistics":"empresas",1:"contratantes"),[])
    }
    if '$isobject(years)!('$isobject(selected)) { do ##class(Inquisidor.Util.Native).Error(400,"Años o selección no válidos.") }
    if 'years.%IsA("%Library.DynamicArray")!('selected.%IsA("%Library.DynamicArray"))!(years.%Size()>100)!(selected.%Size()>100) { do ##class(Inquisidor.Util.Native).Error(400,"Se esperaban listas de hasta cien elementos.") }
    set lines=[],pie=[]
    for s=0:1:selected.%Size()-1 {
        set item=selected.%Get(s),condition="",name=item,company=""
        if pAction="statistics" {
            if '$isobject(item) { do ##class(Inquisidor.Util.Native).Error(400,"Empresa no válida.") }
            set company=item.%Get("NIF"),name=item.%Get("Name",company)
            if company="" { do ##class(Inquisidor.Util.Native).Error(400,"NIF no válido.") }
            set condition=" AND (SELECT COUNT(*) FROM Inquisidor_Object.Adjudicatario W WHERE W.IdExpediente=R.IdExpediente AND W.ClaveResultado=R.Clave)=1 AND EXISTS (SELECT 1 FROM Inquisidor_Object.Adjudicatario W WHERE W.IdExpediente=R.IdExpediente AND W.ClaveResultado=R.Clave AND W.NIF=?)"
        } elseif pAction="statisticsContractors" { set condition=" AND E.Contratante=?",company=item }
        set series=[],total=0
        for y=0:1:years.%Size()-1 {
            set year=years.%Get(y)
            if year'?4N { do ##class(Inquisidor.Util.Native).Error(400,"Los años deben tener cuatro dígitos.") }
            set next=$select(year=9999:"9999-12-32",1:$extract("0000"_(year+1),*-3,*)_"-01-01"),sql="SELECT CAST(SUM(R.ImporteGanador) AS VARCHAR) AS Total"_base_" AND R.FechaAdjudicacion>=? AND R.FechaAdjudicacion<?"_condition
            if condition="" { set rs=##class(Inquisidor.Util.Native).SQL(sql,year_"-01-01",next) } else { set rs=##class(Inquisidor.Util.Native).SQL(sql,year_"-01-01",next,company) }
            do rs.%Next()
            set value=+rs.%Get("Total"),total=total+value
            do series.%Push({"name":(" "_year_" "),"value":(value)})
        }
        do lines.%Push({"name":(name),"series":(series)}),pie.%Push({"name":(name),"value":(total)})
    }
    if pAction="dashboard" { quit {"totals":(lines)} }
    quit {"lineal":(lines),"pie":(pie)}
}

}
