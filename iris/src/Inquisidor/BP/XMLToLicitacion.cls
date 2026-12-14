/// Existing interoperability process: native ATOM parsing and transactional import.
Class Inquisidor.BP.XMLToLicitacion Extends Ens.BusinessProcess
{
Method OnInit() As %Status
{
    try {
        $$$ThrowOnError(##super())
        for directory="/iris-shared/in/","/iris-shared/processed/","/iris-shared/work/","/iris-shared/error/" { $$$ThrowOnError(##class(%File).CreateDirectoryChain(directory)) }
        return $$$OK
    } catch ex { return ex.AsStatus() }
}
Method OnRequest(pRequest As Ens.StreamContainer, Output pResponse As Ens.Response) As %Status
{
    set isZIP=0
    try {
        // The file adapter appends a timestamp to OriginalFilename in WorkPath.
        // Inspect binary signatures so ZIP detection does not depend on that suffix.
        if $isobject(pRequest.Stream) {
            do pRequest.Stream.Rewind()
            set signature=pRequest.Stream.Read(4),isZIP=(signature=$char(80,75,3,4))!(signature=$char(80,75,5,6))!(signature=$char(80,75,7,8))
            do pRequest.Stream.Rewind()
        }
        if isZIP {
            set summary=..ImportZIP(pRequest.Stream,pRequest.OriginalFilename)
        } elseif $isobject(pRequest.Stream) {
            set summary=..ImportStream(pRequest.Stream,pRequest.OriginalFilename)
        } else { set summary=..ImportFile(pRequest.OriginalFilename) }
        $$$LOGINFO(summary.%ToJSON())
        return $$$OK
    } catch ex {
        try {
            if $isobject(pRequest.Stream) {
                set extension=$select(isZIP:".zip",1:".atom")
                set failed=##class(%Stream.FileBinary).%New(),failed.Filename="/iris-shared/error/"_$translate($system.Util.CreateGUID(),"-{}","")_extension
                do pRequest.Stream.Rewind()
                $$$ThrowOnError(failed.CopyFrom(pRequest.Stream))
                $$$ThrowOnError(failed.%Save())
            }
        } catch backupError { $$$LOGERROR("No se pudo conservar el fichero fallido: "_backupError.DisplayString()) }
        $$$LOGERROR(ex.DisplayString())
        return ex.AsStatus()
    }
}
ClassMethod ReadXML(xmlPath As %String) As %String
{
    quit ..ImportFile(xmlPath).%ToJSON()
}
ClassMethod Map(pObject As %RegisteredObject, pNode As %DynamicObject, pSpec As %String)
{
    if '$isobject(pNode) { quit }
    for i=1:1:$length(pSpec,"|") {
        set pair=$piece(pSpec,"|",i),field=$piece(pair,"="),path=$piece(pair,"=",2),kind=$piece(field,":",2),field=$piece(field,":")
        set value=..XMLValue(pNode,path)
        if value="" { continue }
        if (kind="n")!(kind="i") {
            if '$isvalidnum(value) { do ##class(Inquisidor.Util.Native).Error(400,"Valor numérico no válido en "_field) }
            if kind="i",value\1'=value { do ##class(Inquisidor.Util.Native).Error(400,"Se esperaba un entero en "_field) }
            if kind="n",$length($piece(value,".",2))>8 { do ##class(Inquisidor.Util.Native).Error(400,"Precisión superior a ocho decimales en "_field) }
        } elseif kind="b" {
            set value=$zconvert(value,"L")
            if (value'="true")&(value'="false")&(value'="0")&(value'="1") { do ##class(Inquisidor.Util.Native).Error(400,"Booleano no válido en "_field) }
            set value=(value="true")!(value="1")
        }
        set $property(pObject,field)=value
    }
}
ClassMethod Key(pKind As %String, pOrdinal As %Integer, pId As %String = "") As %String
{
    quit $zconvert($system.Encryption.ToHex($system.Encryption.SHAHash(256,$zconvert(pKind_"|"_pOrdinal_"|"_pId,"O","UTF8"))),"L")
}
ClassMethod Project(pObject As %RegisteredObject, pNode As %DynamicObject)
{
    if '$isobject(pNode) { quit }
    do ..Map(pObject,pNode,"Titulo=b:Name|ImporteTotal:n=c:BudgetAmount/b:TotalAmount|ImporteTotalSinImpuestos:n=c:BudgetAmount/b:TaxExclusiveAmount|ValorEstimado:n=c:BudgetAmount/b:EstimatedOverallContractAmount|Localizacion=c:RealizedLocation/b:CountrySubentity|CodigoTerritorial=c:RealizedLocation/b:CountrySubentityCode|Pais=c:RealizedLocation/c:Address/c:Country/b:IdentificationCode|Duracion:n=c:PlannedPeriod/b:DurationMeasure|InicioPrevisto=c:PlannedPeriod/b:StartDate|FinPrevisto=c:PlannedPeriod/b:EndDate")
    set pObject.Moneda=..XMLAttr(pNode,"c:BudgetAmount/b:TaxExclusiveAmount","currencyID")
    if pObject.Moneda="" { set pObject.Moneda=..XMLAttr(pNode,"c:BudgetAmount/b:TotalAmount","currencyID") }
    if pObject.Moneda="" { set pObject.Moneda=..XMLAttr(pNode,"c:BudgetAmount/b:EstimatedOverallContractAmount","currencyID") }
    set pObject.UnidadDuracion=..XMLAttr(pNode,"c:PlannedPeriod/b:DurationMeasure","unitCode")
}
ClassMethod PartyId(pParty As %DynamicObject, pScheme As %String) As %String
{
    if '$isobject(pParty) { quit "" }
    set nodes=..XMLNodes(pParty,"c:PartyIdentification/b:ID"),value=""
    for i=1:1:nodes.Count() {
        set node=nodes.GetAt(i)
        if $zconvert(node.Attributes.%Get("schemeName"),"U")=pScheme { set value=..XMLValue(node) quit }
    }
    quit value
}
ClassMethod ParseHeader(pEntry As %DynamicObject, pHash As %String) As Inquisidor.Object.Expediente
{
    set e=##class(Inquisidor.Object.Expediente).%New(),e.Huella=pHash,e.VersionParser=2,e.Anulado=(pEntry.Name="deleted-entry")
    if e.Anulado { set e.IdLicitacion=pEntry.Attributes.%Get("ref"),e.Actualizado=pEntry.Attributes.%Get("when") }
    else {
        do ..Map(e,pEntry,"IdLicitacion=a:id|Actualizado=a:updated|Titulo=a:title|Resumen=a:summary")
        set links=..XMLNodes(pEntry,"a:link")
        for i=1:1:links.Count() {
            set link=links.GetAt(i),rel=link.Attributes.%Get("rel")
            if (rel="")!(rel="alternate") { set e.URL=link.Attributes.%Get("href") quit }
        }
        set status=..XMLOne(pEntry,"x:ContractFolderStatus")
        if '$isobject(status) { do ##class(Inquisidor.Util.Native).Error(400,"Falta ContractFolderStatus en "_e.IdLicitacion) }
        do ..Map(e,status,"NumeroExpediente=b:ContractFolderID|Estado=xb:ContractFolderStatusCode|TipoContrato=c:ProcurementProject/b:TypeCode|SubtipoContrato=c:ProcurementProject/b:SubTypeCode|Procedimiento=c:TenderingProcess/b:ProcedureCode|Urgencia=c:TenderingProcess/b:UrgencyCode|SistemaContratacion=c:TenderingProcess/b:ContractingSystemCode|MetodoPresentacion=c:TenderingProcess/b:SubmissionMethodCode|FechaLimite=c:TenderingProcess/c:TenderSubmissionDeadlinePeriod/b:EndDate|HoraLimite=c:TenderingProcess/c:TenderSubmissionDeadlinePeriod/b:EndTime|SujetoRegulacionArmonizada:b=xb:SubjectToRegulationIndicator|ContratoMixto:b=c:ProcurementProject/b:MixedContractIndicator|LegislacionNacional=c:TenderingTerms/b:NationalCode")
        do ..Project(e,..XMLOne(status,"c:ProcurementProject"))
        // ATOM title identifies the source notice; the project name remains in each lot.
        set e.Titulo=..XMLValue(pEntry,"a:title")
        set buyer=..XMLOne(status,"x:LocatedContractingParty/c:Party")
        if $isobject(buyer) {
            set e.Contratante=..XMLValue(buyer,"c:PartyName/b:Name"),e.ContratanteNIF=..PartyId(buyer,"NIF"),e.ContratanteDIR3=..PartyId(buyer,"DIR3"),e.ContratantePlataforma=..PartyId(buyer,"ID_PLATAFORMA"),e.URLContratante=..XMLValue(buyer,"b:WebsiteURI")
        }
        set e.PerfilContratante=..XMLValue(status,"x:LocatedContractingParty/b:BuyerProfileURIID"),e.Prorrogas=..XMLValue(status,"c:ProcurementProject/c:ContractExtension/c:OptionValidityPeriod/b:Description")
        set hierarchy=..XMLNodes(status,"x:LocatedContractingParty/c:ParentLocatedParty"),parts=[]
        if hierarchy.Count() { do ..Hierarchy(hierarchy.GetAt(1),parts) }
        set e.JerarquiaOrganismo=parts.%ToJSON()
    }
    if e.IdLicitacion="" { do ##class(Inquisidor.Util.Native).Error(400,"Evento ATOM sin identificador.") }
    set e.ActualizadoUTC=##class(Inquisidor.Util.Native).UTC(e.Actualizado)
    if e.ActualizadoUTC="" { do ##class(Inquisidor.Util.Native).Error(400,"Evento ATOM sin fecha de actualización.") }
    quit e
}
ClassMethod Hierarchy(pNode As %DynamicObject, pParts As %DynamicArray)
{
    set name=..XMLValue(pNode,"c:PartyName/b:Name")
    if name'="" { do pParts.%Push(name) }
    set parent=..XMLOne(pNode,"c:ParentLocatedParty")
    if $isobject(parent) { do ..Hierarchy(parent,pParts) }
}
ClassMethod SaveChildren(pEntry As %DynamicObject, pId As %String)
{
    set status=..XMLOne(pEntry,"x:ContractFolderStatus"),lots=..XMLNodes(status,"c:ProcurementProjectLot")
    for i=1:1:lots.Count() {
        set node=lots.GetAt(i),lot=##class(Inquisidor.Object.Lote).%New(),lot.IdExpediente=pId,lot.Orden=i,lot.IdLote=..XMLValue(node,"b:ID"),lot.Clave=..Key("lote",i,lot.IdLote)
        do ..Project(lot,..XMLOne(node,"c:ProcurementProject")),##class(Inquisidor.Util.Native).Save(lot)
        if lot.IdLote'="" { set lotCount(lot.IdLote)=$get(lotCount(lot.IdLote))+1,lotKeys(lot.IdLote)=lot.Clave }
        do ..CPVs(..XMLOne(node,"c:ProcurementProject"),pId,lot.Clave)
    }
    do ..CPVs(..XMLOne(status,"c:ProcurementProject"),pId,"")
    set results=..XMLNodes(status,"c:TenderResult")
    for i=1:1:results.Count() {
        set node=results.GetAt(i),result=##class(Inquisidor.Object.ResultadoAdjudicacion).%New(),result.IdExpediente=pId,result.Orden=i,result.Clave=..Key("resultado",i)
        do ..Map(result,node,"CodigoResultado=b:ResultCode|Descripcion=b:Description|FechaAdjudicacion=b:AwardDate|FechaInicio=b:StartDate|IdLote=c:AwardedTenderedProject/b:ProcurementProjectLotID|NumeroContrato=c:Contract/b:ID|FechaContrato=c:Contract/b:IssueDate|ImporteGanador:n=c:AwardedTenderedProject/c:LegalMonetaryTotal/b:PayableAmount|ImporteGanadorSinImpuestos:n=c:AwardedTenderedProject/c:LegalMonetaryTotal/b:TaxExclusiveAmount|OfertasRecibidas:i=b:ReceivedTenderQuantity|OfertasPymes:i=b:SMEsReceivedTenderQuantity|OfertasUE:i=b:EUReceivedTenderQuantity|OfertasNoUE:i=b:NonEUReceivedTenderQuantity|OfertaMinima:n=b:LowerTenderAmount|OfertaMaxima:n=b:HigherTenderAmount|OfertasAnormalmenteBajas:b=b:AbnormallyLowTendersIndicator|AdjudicatarioPyme:b=b:SMEAwardedIndicator")
        if result.IdLote'="" { if $get(lotCount(result.IdLote))=1 { set result.ClaveLote=lotKeys(result.IdLote) } }
        set result.Moneda=..XMLAttr(node,"c:AwardedTenderedProject/c:LegalMonetaryTotal/b:TaxExclusiveAmount","currencyID")
        if result.Moneda="" { set result.Moneda=..XMLAttr(node,"c:AwardedTenderedProject/c:LegalMonetaryTotal/b:PayableAmount","currencyID") }
        set result.MonedaOfertaMinima=..XMLAttr(node,"b:LowerTenderAmount","currencyID"),result.MonedaOfertaMaxima=..XMLAttr(node,"b:HigherTenderAmount","currencyID")
        do ##class(Inquisidor.Util.Native).Save(result)
        set winners=..XMLNodes(node,"c:WinningParty")
        for j=1:1:winners.Count() {
            set party=winners.GetAt(j),winner=##class(Inquisidor.Object.Adjudicatario).%New(),winner.IdExpediente=pId,winner.ClaveResultado=result.Clave,winner.Orden=j
            do ..Map(winner,party,"Nombre=c:PartyName/b:Name|Pais=c:PostalAddress/c:Country/b:IdentificationCode|CodigoTerritorial=c:PostalAddress/b:CountrySubentityCode|Ciudad=c:PostalAddress/b:CityName|CodigoPostal=c:PostalAddress/b:PostalZone")
            set winner.NIF=..PartyId(party,"NIF"),ids=..XMLNodes(party,"c:PartyIdentification/b:ID"),identifiers=[]
            for k=1:1:ids.Count() { set item=ids.GetAt(k) do identifiers.%Push({"esquema":(item.Attributes.%Get("schemeName")),"valor":(..XMLValue(item))}) }
            set winner.Identificadores=identifiers.%ToJSON()
            do ##class(Inquisidor.Util.Native).Save(winner)
        }
    }
    do ..Publications(status,pId)
}
ClassMethod CPVs(pProject As %DynamicObject, pId As %String, pLot As %String)
{
    if '$isobject(pProject) { quit }
    set nodes=..XMLNodes(pProject,"c:RequiredCommodityClassification/b:ItemClassificationCode")
    for i=1:1:nodes.Count() {
        set node=nodes.GetAt(i),cpv=##class(Inquisidor.Object.CodigoCPV).%New(),cpv.IdExpediente=pId,cpv.ClaveLote=pLot,cpv.Orden=i,cpv.Codigo=..XMLValue(node),cpv.Esquema=node.Attributes.%Get("listURI")
        do ##class(Inquisidor.Util.Native).Save(cpv)
    }
}
ClassMethod Publications(pStatus As %DynamicObject, pId As %String)
{
    set notices=..XMLNodes(pStatus,"x:ValidNoticeInfo"),order=0
    for i=1:1:notices.Count() {
        set notice=notices.GetAt(i),media=..XMLNodes(notice,"x:AdditionalPublicationStatus")
        if 'media.Count() { do media.Insert(notice) }
        for j=1:1:media.Count() {
            set node=media.GetAt(j),references=..XMLNodes(node,"x:AdditionalPublicationDocumentReference")
            if 'references.Count() { do references.Insert(node) }
            for k=1:1:references.Count() {
                set reference=references.GetAt(k),publication=##class(Inquisidor.Object.Publicacion).%New(),order=order+1,publication.IdExpediente=pId,publication.Orden=order,publication.TipoAnuncio=..XMLValue(notice,"xb:NoticeTypeCode"),publication.Medio=..XMLValue(node,"xb:PublicationMediaName")
                do ..Map(publication,reference,"Fecha=b:IssueDate|TipoDocumento=b:DocumentTypeCode|URL=c:Attachment/c:ExternalReference/b:URI")
                do ##class(Inquisidor.Util.Native).Save(publication)
            }
        }
    }
}

ClassMethod ImportFile(pPath As %String) As %DynamicObject
{
    set file=##class(%Stream.FileBinary).%New()
    $$$ThrowOnError(file.LinkToFile(pPath))
    quit ..ImportStream(file,pPath)
}
ClassMethod ImportStream(pStream As %Stream.Object, pSource As %String) As %DynamicObject
{
    do pStream.Rewind()
    set bytes=$system.Encryption.SHAHashStream(256,pStream,.sc)
    $$$ThrowOnError(sc)
    set sourceHash=$zconvert($system.Encryption.ToHex(bytes),"L")
    do pStream.Rewind()
    $$$ThrowOnError(##class(%XML.TextReader).ParseStream(pStream,.reader))
    set stats={"applied":0,"duplicate":0,"older":0,"lots":0,"results":0}
    while reader.Read() {
        if reader.NodeType="error" { do ##class(Inquisidor.Util.Native).Error(400,"XML no válido: "_reader.Value) }
        if reader.NodeType'="element" { continue }
        if '((reader.LocalName="entry")&(reader.NamespaceUri=..XMLURI("a")))&'((reader.LocalName="deleted-entry")&(reader.NamespaceUri=..XMLURI("t"))) { continue }
        set raw=##class(%Stream.GlobalCharacter).%New(),namespaces=0
        set node=..XMLReadNode(reader,raw,.namespaces),hash=##class(Inquisidor.Util.Native).Hash(raw)
        set header=..ParseHeader(node,hash),outcome=..ApplyEntry(header,node,raw,pSource,sourceHash)
        do stats.%Set(outcome,stats.%Get(outcome)+1)
        if outcome="applied",'header.Anulado {
            set status=..XMLOne(node,"x:ContractFolderStatus")
            set stats.lots=stats.lots+..XMLNodes(status,"c:ProcurementProjectLot").Count(),stats.results=stats.results+..XMLNodes(status,"c:TenderResult").Count()
        }
        kill namespaces
    }
    quit stats
}
ClassMethod ApplyEntry(pHeader As Inquisidor.Object.Expediente, pNode As %DynamicObject, pRaw As %Stream.Object, pSource As %String, pSourceHash As %String) As %String
{
    set id=pHeader.IdLicitacion,level=$tlevel
    if '##class(Inquisidor.Util.ImportLock).Acquire(id) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Expediente ocupado: "_id)) }
    try {
        tstart
        set previous=##class(Inquisidor.Object.Expediente).IdentificadorOpen(id),outcome="applied"
        if $isobject(previous) {
            if pHeader.ActualizadoUTC]previous.ActualizadoUTC { set outcome="applied" }
            elseif pHeader.ActualizadoUTC'=previous.ActualizadoUTC { set outcome="older" }
            elseif pHeader.Huella=previous.Huella { set outcome="duplicate" }
            elseif pHeader.Anulado { set outcome="applied" }
            elseif previous.Anulado { set outcome="older" }
            else { do ##class(Inquisidor.Util.Native).Error(409,"Contenido distinto con la misma fecha de actualización: "_id) }
        }
        if '$isobject(previous) { do ##class(Inquisidor.Util.Native).Save(pHeader) }
        if '##class(Inquisidor.Object.VersionExpediente).IdentificadorExists(id,pHeader.Huella) {
            set version=##class(Inquisidor.Object.VersionExpediente).%New(),version.IdExpediente=id,version.Actualizado=pHeader.Actualizado,version.ActualizadoUTC=pHeader.ActualizadoUTC,version.Huella=pHeader.Huella
            set version.TipoEvento=$select(pHeader.Anulado:"deleted-entry",1:"entry"),version.ArchivoOrigen=pSource,version.HuellaArchivo=pSourceHash,version.FechaImportacionUTC=##class(Inquisidor.Util.Native).Now(),version.VersionParser=2,version.XmlOrigen=pRaw
            do ##class(Inquisidor.Util.Native).Save(version)
        }
        if outcome="applied" {
            if $isobject(previous) {
                if pHeader.Anulado {
                    set previous.Anulado=1,previous.Actualizado=pHeader.Actualizado,previous.ActualizadoUTC=pHeader.ActualizadoUTC,previous.Huella=pHeader.Huella,previous.VersionParser=2
                } else {
                    set fields=##class(Inquisidor.Util.Native).Fields("Inquisidor.Object.Expediente"),it=fields.%GetIterator()
                    while it.%GetNext(.name,.type) { set $property(previous,name)=$property(pHeader,name) }
                }
                do ##class(Inquisidor.Util.Native).Save(previous)
            }
            if 'pHeader.Anulado {
                for table="Adjudicatario","CodigoCPV","Publicacion","ResultadoAdjudicacion","Lote" { do ##class(Inquisidor.Util.Native).SQL("DELETE FROM Inquisidor_Object."_table_" WHERE IdExpediente=?",id) }
                do ..SaveChildren(pNode,id)
            }
            do ##class(Inquisidor.Riesgo.Evaluador).Save(id)
        }
        tcommit
        do ##class(Inquisidor.Util.ImportLock).Release(id)
        return outcome
    } catch ex {
        if $tlevel>level { trollback 1 }
        do ##class(Inquisidor.Util.ImportLock).Release(id)
        throw ex
    }
}

/// ZIP capture stays in this process; every ATOM uses the same transactional importer.
ClassMethod ImportZIP(pInput As %Stream.Object, pSource As %String) As %DynamicObject
{
    set directory="/iris-shared/work/zip-"_$translate($system.Util.CreateGUID(),"-{}","")_"/"
    $$$ThrowOnError(##class(%File).CreateDirectoryChain(directory))
    set archive=directory_"source.tmp",listing=directory_"members.txt",file=##class(%Stream.FileBinary).%New(),file.Filename=archive
    do pInput.Rewind()
    $$$ThrowOnError(file.CopyFrom(pInput))
    $$$ThrowOnError(file.%Save())
    kill file
    do ##class(Inquisidor.Adapter.ZipFileInboundAdapter).ZIPList(archive,listing)
    set lines=##class(%Stream.FileCharacter).%New()
    $$$ThrowOnError(lines.LinkToFile(listing))
    set stats={"archivos":0,"applied":0,"duplicate":0,"older":0,"lots":0,"results":0},ordinal=0
    while 'lines.AtEnd {
        set member=$zstrip(lines.ReadLine(),">W")
        if member="" { continue }
        if $zconvert($extract(member,*-4,*),"L")'=".atom" { continue }
        if $data(seen(member)) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Miembro duplicado en el ZIP: "_member)) }
        set seen(member)=1,ordinal=ordinal+1,path=directory_ordinal_".atom"
        do ##class(Inquisidor.Adapter.ZipFileInboundAdapter).Member(archive,member,path)
        set data=##class(%Stream.FileBinary).%New()
        $$$ThrowOnError(data.LinkToFile(path))
        set result=..ImportStream(data,pSource_"#"_member)
        kill data
        for key="applied","duplicate","older","lots","results" { do stats.%Set(key,stats.%Get(key)+result.%Get(key)) }
        set stats.archivos=ordinal
        do ##class(%File).Delete(path)
        do ##class(Ens.Util.Log).LogInfo("Inquisidor.BP.XMLToLicitacion","ImportZIP","ZIP "_pSource_": "_ordinal_" ATOM procesados. "_member)
    }
    kill lines
    if 'ordinal { $$$ThrowStatus($SYSTEM.Status.Error(5001,"El ZIP no contiene ficheros ATOM.")) }
    do ##class(%File).Delete(listing),##class(%File).Delete(archive),##class(%File).RemoveDirectory(directory)
    quit stats
}

ClassMethod XMLURI(pPrefix As %String) As %String
{
    quit $case(pPrefix,"a":"http://www.w3.org/2005/Atom","t":"http://purl.org/atompub/tombstones/1.0","b":"urn:dgpe:names:draft:codice:schema:xsd:CommonBasicComponents-2","c":"urn:dgpe:names:draft:codice:schema:xsd:CommonAggregateComponents-2","x":"urn:dgpe:names:draft:codice-place-ext:schema:xsd:CommonAggregateComponents-2","xb":"urn:dgpe:names:draft:codice-place-ext:schema:xsd:CommonBasicComponents-2",:"")
}
ClassMethod XMLNodes(pNode As %DynamicObject, pPath As %String) As %ListOfObjects
{
    set current=##class(%ListOfObjects).%New()
    if '$isobject(pNode) { quit current }
    do current.Insert(pNode)
    if pPath="" { quit current }
    for level=1:1:$length(pPath,"/") {
        set segment=$piece(pPath,"/",level),prefix=$piece(segment,":"),name=$piece(segment,":",2),next=##class(%ListOfObjects).%New()
        for i=1:1:current.Count() {
            set parent=current.GetAt(i)
            for j=0:1:parent.Children.%Size()-1 {
                set child=parent.Children.%Get(j)
                if (child.Name=name)&(child.URI=..XMLURI(prefix)) { do next.Insert(child) }
            }
        }
        set current=next
    }
    quit current
}
ClassMethod XMLOne(pNode As %DynamicObject, pPath As %String) As %DynamicObject
{
    set nodes=..XMLNodes(pNode,pPath)
    quit $select(nodes.Count():nodes.GetAt(1),1:"")
}
ClassMethod XMLValue(pNode As %DynamicObject, pPath As %String = "") As %String
{
    set node=..XMLOne(pNode,pPath)
    quit $select($isobject(node):$zstrip(node.Text,"<>W"),1:"")
}
ClassMethod XMLAttr(pNode As %DynamicObject, pPath As %String, pName As %String) As %String
{
    set node=..XMLOne(pNode,pPath)
    quit $select($isobject(node):node.Attributes.%Get(pName),1:"")
}
ClassMethod XMLEscape(pText As %String) As %String
{
    quit $replace($replace($replace($replace(pText,"&","&amp;"),"<","&lt;"),">","&gt;"),"""","&quot;")
}
ClassMethod XMLPrefix(pURI As %String, ByRef pNamespaces) As %String
{
    if pURI="" { quit "" }
    if pURI="http://www.w3.org/XML/1998/namespace" { quit "xml:" }
    if '$data(pNamespaces(pURI)) { set pNamespaces=pNamespaces+1,pNamespaces(pURI)="n"_pNamespaces }
    quit pNamespaces(pURI)_":"
}
ClassMethod XMLReadNode(pReader As %XML.TextReader, pRaw As %Stream.Object, ByRef pNamespaces, pDepth As %Integer = 0) As %DynamicObject
{
    if pDepth>128 { do ##class(Inquisidor.Util.Native).Error(400,"XML demasiado anidado.") }
    set node={"Name":(pReader.LocalName),"URI":(pReader.NamespaceUri),"Text":"","Attributes":{},"Children":[]},attributes=pReader.AttributeCount
    set prefix=..XMLPrefix(node.URI,.pNamespaces),tag=prefix_node.Name
    do pRaw.Write("<"_tag_$select(prefix="":"",1:" xmlns:"_$piece(prefix,":")_"="""_..XMLEscape(node.URI)_""""))
    set declared("$"_prefix)=1
    for i=1:1:attributes {
        if 'pReader.MoveToAttributeIndex(i) { continue }
        set name=pReader.LocalName,uri=pReader.NamespaceUri,value=pReader.Value
        if (uri="http://www.w3.org/2000/xmlns/")!(pReader.Name="xmlns") { continue }
        do node.Attributes.%Set(name,value)
        set ap=..XMLPrefix(uri,.pNamespaces)
        if (ap'="")&('$data(declared("$"_ap))) { do pRaw.Write(" xmlns:"_$piece(ap,":")_"="""_..XMLEscape(uri)_"""") set declared("$"_ap)=1 }
        do pRaw.Write(" "_ap_name_"="""_..XMLEscape(value)_"""")
    }
    do pReader.MoveToElement(),pRaw.Write(">")
    // TextReader exposes SAX end events for empty elements as well.
    set closed=0
    while pReader.Read() {
        if pReader.NodeType="error" { do ##class(Inquisidor.Util.Native).Error(400,"XML no válido: "_pReader.Value) }
        if pReader.NodeType="endelement" { set closed=1 quit }
        if pReader.NodeType="element" { do node.Children.%Push(..XMLReadNode(pReader,pRaw,.pNamespaces,pDepth+1)) }
        elseif (pReader.NodeType="chars")!(pReader.NodeType="cdata")!(pReader.NodeType="ignorablewhitespace") {
            set node.Text=node.Text_pReader.Value
            do pRaw.Write(..XMLEscape(pReader.Value))
        }
    }
    if 'closed { do ##class(Inquisidor.Util.Native).Error(400,"XML incompleto.") }
    do pRaw.Write("</"_tag_">")
    quit node
}
}
