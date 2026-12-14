/// Freeze exact source/label versions. No reviewer notes or identifiers are features.
Class Inquisidor.Riesgo.DatosML Extends %RegisteredObject
{
ClassMethod Features() As %String
{
    quit "NumeroLotes,NumeroResultados,RegistrosAdjudicatario,MinimoOfertas,FraccionOfertaUnica,ResultadosConOfertas,RatioAdjudicacionMinimo,RatioAdjudicacionMaximo,ResultadosComparables,PlazoPresentacionDias,ResultadosOfertasBajas,ResultadosConIndicadorBajas,Procedimiento,Urgencia,TipoContrato,DivisionCPV"
}
ClassMethod Hash(pValue As %String) As %String
{
    quit $system.Encryption.Base64Encode($system.Encryption.SHAHash(256,$zconvert(pValue,"O","UTF8")))
}
ClassMethod Policy() As %DynamicObject
{
    quit {"minEtiquetas":200,"minEntrenamiento":120,"minValidacion":50,"minClaseEntrenamiento":30,"minClaseValidacion":15,"minGruposEntrenamiento":50,"minGruposValidacion":20,"fraccionValidacion":0.3,"precisionMinima":0.8,"recallMinimo":0.7,"f1Minimo":0.75,"exactitudEquilibradaMinima":0.75,"aucMinima":0.75,"limiteInferiorPrecision":0.6,"limiteInferiorRecall":0.5,"maxFilas":50000}
}
ClassMethod EmptyCount() As %DynamicObject
{
    quit {"total":0,"positivas":0,"negativas":0,"grupos":0}
}
ClassMethod Prepare(Output pRows As %DynamicArray) As %DynamicObject
{
    set fields=..Features(),selection=""
    for i=1:1:$length(fields,",") { set selection=selection_",A."_$piece(fields,",",i) }
    set sql="SELECT TOP 50001 A.IdExpediente,A.HuellaOrigen,R.ID AS RevisionID,R.NumeroEdicion,R.RequiereRevision,CASE WHEN A.EvaluadoUTC>R.FechaRevisionUTC THEN A.EvaluadoUTC ELSE R.FechaRevisionUTC END AS Disponible,E.ContratanteNIF,E.ContratanteDIR3,E.ContratantePlataforma,E.Contratante,E.NumeroExpediente"_selection_" FROM Inquisidor_Riesgo.Analisis A JOIN Inquisidor_Riesgo.Revision R ON R.IdExpediente=A.IdExpediente AND R.HuellaOrigen=A.HuellaOrigen AND R.VersionCaracteristicas=A.VersionCaracteristicas JOIN Inquisidor_Object.Expediente E ON E.IdLicitacion=A.IdExpediente AND E.Huella=A.HuellaOrigen WHERE A.Activo=1 AND E.Anulado=0 AND A.NumeroResultados>0 AND A.VersionCaracteristicas='1.0' AND R.RequiereRevision IS NOT NULL AND R.Autor IS NOT NULL AND R.FechaRevisionUTC IS NOT NULL ORDER BY Disponible,A.IdExpediente"
    set rs=##class(Inquisidor.Riesgo.GestorML).SQL(sql),rows=[],pRows=[],available=0,excluded=0,dates=0
    while rs.%Next() {
        set available=available+1
        if available>50000 { do ##class(Inquisidor.Riesgo.ServicioML).Reject(409,"El conjunto supera 50000 etiquetas. Define una cohorte antes de entrenar.") }
        set buyer=rs.%Get("ContratanteNIF")
        if buyer="" { set buyer=rs.%Get("ContratanteDIR3") }
        if buyer="" { set buyer=rs.%Get("ContratantePlataforma") }
        if buyer="" { set buyer=rs.%Get("Contratante") }
        set buyer=$zconvert($zstrip(buyer,"<>W"),"U"),number="",raw=$zconvert(rs.%Get("NumeroExpediente"),"U")
        for i=1:1:$length(raw) { set c=$extract(raw,i) if c?1AN { set number=number_c } }
        if (buyer="")!(number="") { set excluded=excluded+1 continue }
        set stamp=rs.%Get("Disponible")
        if (stamp'?4N1"-"2N1"-"2N1"T".E)!($extract(stamp,*)'="Z") { set dates=dates+1 continue }
        set group=..Hash(buyer_$char(1)_number),values={}
        for i=1:1:$length(fields,",") {
            set name=$piece(fields,",",i),v=rs.%Get(name)
            if v="" { do values.%Set(name,"","null") } elseif i>12 { do values.%Set(name,v) } else { do values.%Set(name,+v,"number") }
        }
        set row={"id":(rs.%Get("IdExpediente")),"huella":(rs.%Get("HuellaOrigen")),"revisionId":(rs.%Get("RevisionID")),"edicion":(rs.%Get("NumeroEdicion")),"label":(rs.%Get("RequiereRevision")),"disponibleUTC":(stamp),"grupo":(group),"features":(values)}
        do rows.%Push(row)
    }
    set total=rows.%Size(),index=(total*0.7)\1-1,cutoff="",purged=0,train=..EmptyCount(),valid=..EmptyCount()
    if index<0 { set index=0 }
    if total>1 {
        set cutoff=rows.%Get(index).disponibleUTC
        for i=0:1:total-1 {
            set row=rows.%Get(i),group=row.grupo,side=$select(row.disponibleUTC']cutoff:1,1:2)
            set groups(group,side)=1
        }
        for i=0:1:total-1 {
            set row=rows.%Get(i),group=row.grupo
            if $data(groups(group,1))&$data(groups(group,2)) { set purged=purged+1 continue }
            set split=$select($data(groups(group,1)):"entrenamiento",1:"validacion"),row.conjunto=split
            set counts=$select(split="entrenamiento":train,1:valid)
            set counts.total=counts.total+1
            if row.label { set counts.positivas=counts.positivas+1 } else { set counts.negativas=counts.negativas+1 }
            if '$data(counted(split,group)) { set counts.grupos=counts.grupos+1,counted(split,group)=1 }
            do pRows.%Push(row)
        }
    }
    set report={"etiquetas":(total),"etiquetasDisponibles":(available),"excluidasSinGrupoOVersion":(excluded),"excluidasFecha":(dates),"purgadasPorGrupo":(purged),"corteUTC":(cutoff),"entrenamiento":(train),"validacion":(valid),"comprobadoUTC":(##class(Inquisidor.Riesgo.GestorML).Now())}
    set report.motivos=..Gates(report)
    do report.%Set("apto",report.motivos.%Size()=0,"boolean")
    quit report
}
ClassMethod Gates(pData As %DynamicObject) As %DynamicArray
{
    set reasons=[],policy=..Policy(),retained=pData.entrenamiento.total+pData.validacion.total
    if retained<policy.minEtiquetas { do reasons.%Push("Se necesitan 200 etiquetas humanas utilizables tras las exclusiones.") }
    for i=1:1:2 {
        set split=$select(i=1:"entrenamiento",1:"validacion"),c=pData.%Get(split)
        set minimum=$select(i=1:120,1:50),perclass=$select(i=1:30,1:15),groups=$select(i=1:50,1:20)
        if c.total<minimum { do reasons.%Push(split_": se necesitan "_minimum_" casos.") }
        if (c.positivas<perclass)!(c.negativas<perclass) { do reasons.%Push(split_": se necesitan "_perclass_" etiquetas de cada clase.") }
        if c.grupos<groups { do reasons.%Push(split_": se necesitan "_groups_" grupos de expedientes.") }
    }
    quit reasons
}
ClassMethod Freeze(pId As %String, pRows As %DynamicArray)
{
    set fields=..Features()
    for i=0:1:pRows.%Size()-1 {
        set row=pRows.%Get(i),sample=##class(Inquisidor.Riesgo.MuestraML).%New()
        set sample.IdEjecucion=pId,sample.IdExpediente=row.id,sample.HuellaOrigen=row.huella
        set sample.IdRevision=row.revisionId,sample.EdicionRevision=row.edicion,sample.Grupo=row.grupo
        set sample.DisponibleUTC=row.disponibleUTC,sample.Conjunto=row.conjunto,sample.RequiereRevision=row.label
        for f=1:1:$length(fields,",") { set name=$piece(fields,",",f) set $property(sample,name)=row.features.%Get(name) }
        $$$ThrowOnError(sample.%Save())
    }
}
ClassMethod Digest(pId As %String) As %String
{
    set rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT ID FROM Inquisidor_Riesgo.MuestraML WHERE IdEjecucion=? ORDER BY IdExpediente",pId),hash="",fields=..Features()
    while rs.%Next() {
        set obj=##class(Inquisidor.Riesgo.MuestraML).%OpenId(rs.%Get("ID")),row=[]
        do row.%Push(obj.IdExpediente),row.%Push(obj.HuellaOrigen),row.%Push(obj.IdRevision),row.%Push(obj.EdicionRevision),row.%Push(obj.Grupo),row.%Push(obj.DisponibleUTC),row.%Push(obj.Conjunto),row.%Push(obj.RequiereRevision)
        for i=1:1:$length(fields,",") { do row.%Push($property(obj,$piece(fields,",",i))) }
        set hash=..Hash(hash_row.%ToJSON())
    }
    quit hash
}
ClassMethod Changed(pId As %String) As %Integer
{
    set rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT COUNT(*) AS N FROM Inquisidor_Riesgo.MuestraML M LEFT JOIN Inquisidor_Riesgo.Revision R ON R.ID=M.IdRevision WHERE M.IdEjecucion=? AND (R.ID IS NULL OR R.NumeroEdicion IS NULL OR R.NumeroEdicion<>M.EdicionRevision OR R.RequiereRevision IS NULL OR R.RequiereRevision<>M.RequiereRevision OR R.HuellaOrigen<>M.HuellaOrigen OR R.VersionCaracteristicas<>'1.0')",pId)
    do rs.%Next()
    quit rs.%Get("N")
}
}
