/// Native regression checks for the small example, never for the annual ZIP.
Class Inquisidor.Tests.ImportTests Extends %RegisteredObject
{
ClassMethod Assert(pCondition As %Boolean, pMessage As %String)
{
    if 'pCondition { $$$ThrowStatus($SYSTEM.Status.Error(5001,pMessage)) }
}
ClassMethod EmbeddedDownload() As %Status [ Language = python ]
{
    import iris
    import requests
    from pathlib import Path
    from tempfile import TemporaryDirectory
    from unittest.mock import MagicMock, patch

    downloader = iris.cls("Inquisidor.Adapter.ZipFileInboundAdapter")
    with TemporaryDirectory(dir="/iris-shared/work") as directory:
        response = MagicMock()
        response.__enter__.return_value = response
        response.iter_content.return_value = [b"PK\x03\x04", b"fixture", b""]
        with patch("requests.get", return_value=response) as get:
            assert downloader.ConnectAndDownload(directory, "https://example.invalid/catalogue") == 1
            assert get.call_args.kwargs["stream"] is True
            assert get.call_args.kwargs["timeout"] == (30, 600)
            assert "verify" not in get.call_args.kwargs  # requests verifies TLS by default
        files = list(Path(directory).iterdir())
        assert len(files) == 1 and files[0].suffix == ".zip"
        assert files[0].read_bytes() == b"PK\x03\x04fixture"
        with patch("requests.get") as get:
            try:
                downloader.ConnectAndDownload(directory, "https://example.invalid/catalogue")
            except Exception:
                pass
            else:
                raise AssertionError("A pending ZIP must not be overwritten")
            get.assert_not_called()
        files[0].unlink()
        response.raise_for_status.side_effect = requests.HTTPError("HTTP test failure")
        with patch("requests.get", return_value=response):
            try:
                downloader.ConnectAndDownload(directory, "https://example.invalid/catalogue")
            except Exception:
                pass
            else:
                raise AssertionError("HTTP failures must reach the production")
        assert list(Path(directory).iterdir()) == []
        response.raise_for_status.side_effect = None
        def interrupted(chunk_size):
            yield b"partial"
            raise requests.ConnectionError("Interrupted test stream")
        response.iter_content.side_effect = interrupted
        with patch("requests.get", return_value=response):
            try:
                downloader.ConnectAndDownload(directory, "https://example.invalid/catalogue")
            except Exception:
                pass
            else:
                raise AssertionError("Interrupted downloads must fail")
        assert list(Path(directory).iterdir()) == []
    return 1
}
ClassMethod Count(pTable As %String) As %Integer
{
    set rs=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N FROM Inquisidor_Object."_pTable)
    do rs.%Next()
    quit rs.%Get("N")
}
ClassMethod API(pAction As %String, pBody As %DynamicObject, pActor As %String = "native-reviewer") As %DynamicObject
{
    quit {}.%FromJSON(##class(Inquisidor.API.Expedientes).DispatchStream(pAction,pBody.%ToJSON(),pActor))
}
ClassMethod WaitForImport(pZIP As %Boolean = 0) As %Status
{
    try {
        for attempt=1:1:200 {
            if pZIP {
                set rs=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N FROM Ens_Util.Log WHERE Text LIKE ?", "%"_"""archivos"":1,""applied"":0,""duplicate"":304,""older"":6"_"%")
                do rs.%Next()
                if rs.%Get("N") { return $$$OK }
            } elseif ..Count("VersionExpediente")=310 { return $$$OK }
            hang 0.2
        }
        $$$ThrowStatus($SYSTEM.Status.Error(5001,"Timed out waiting for the small fixture in the production"))
    } catch ex { return ex.AsStatus() }
}
ClassMethod Event(pDate As %String, pBody As %String = "", pDeleted As %Boolean = 0) As %DynamicObject
{
    set stream=##class(%Stream.TmpCharacter).%New()
    if pDeleted {
        do stream.Write("<deleted-entry xmlns=""http://purl.org/atompub/tombstones/1.0"" ref=""urn:test:native"" when="""_pDate_"""/>")
    } else {
        do stream.Write("<entry xmlns=""http://www.w3.org/2005/Atom"" xmlns:x="""_##class(Inquisidor.BP.XMLToLicitacion).XMLURI("x")_""" xmlns:b="""_##class(Inquisidor.BP.XMLToLicitacion).XMLURI("b")_""" xmlns:c="""_##class(Inquisidor.BP.XMLToLicitacion).XMLURI("c")_""" xmlns:xb="""_##class(Inquisidor.BP.XMLToLicitacion).XMLURI("xb")_""">")
        do stream.Write("<id>urn:test:native</id><updated>"_pDate_"</updated><link href=""https://example.invalid/""/><title>Árbol &amp; prueba</title><x:ContractFolderStatus><b:ContractFolderID>TEST</b:ContractFolderID><xb:ContractFolderStatusCode>ADJ</xb:ContractFolderStatusCode>"_pBody_"</x:ContractFolderStatus></entry>")
    }
    do stream.Rewind()
    quit ##class(Inquisidor.BP.XMLToLicitacion).ImportStream(stream,"synthetic.atom")
}
ClassMethod EdgeCases()
{
    // Roll back all synthetic records, independently of the real small example.
    tstart
    try {
        set body="<c:ProcurementProjectLot><b:ID>L1</b:ID><c:ProcurementProject><b:Name>Lote uno</b:Name><c:BudgetAmount><b:TaxExclusiveAmount currencyID=""EUR"">100.12345678</b:TaxExclusiveAmount></c:BudgetAmount><c:RequiredCommodityClassification><b:ItemClassificationCode>45000000</b:ItemClassificationCode></c:RequiredCommodityClassification></c:ProcurementProject></c:ProcurementProjectLot>"
        set body=body_"<c:TenderResult><b:ReceivedTenderQuantity>1</b:ReceivedTenderQuantity><b:AbnormallyLowTendersIndicator>false</b:AbnormallyLowTendersIndicator><c:AwardedTenderedProject><b:ProcurementProjectLotID>L1</b:ProcurementProjectLotID><c:LegalMonetaryTotal><b:TaxExclusiveAmount currencyID=""EUR"">99.12345678</b:TaxExclusiveAmount></c:LegalMonetaryTotal></c:AwardedTenderedProject><c:WinningParty><c:PartyName><b:Name>Uno</b:Name></c:PartyName></c:WinningParty><c:WinningParty><c:PartyName><b:Name>Dos</b:Name></c:PartyName></c:WinningParty></c:TenderResult>"
        set body=body_"<c:TenderResult><c:AwardedTenderedProject><b:ProcurementProjectLotID>NO_EXISTE</b:ProcurementProjectLotID><c:LegalMonetaryTotal><b:TaxExclusiveAmount currencyID=""USD"">110</b:TaxExclusiveAmount></c:LegalMonetaryTotal></c:AwardedTenderedProject></c:TenderResult>"
        set first=..Event("2024-01-01T10:00:00+01:00",body)
        do ..Assert(first.applied=1,"Synthetic entry imported")
        set detail=##class(Inquisidor.API.Expedientes).Detail("urn:test:native",0),r=detail.resultados.%Get(0),unknown=detail.resultados.%Get(1)
        do ..Assert(detail.expediente.Titulo="Árbol & prueba","Unicode and XML entities")
        do ..Assert(detail.expediente.ActualizadoUTC["T09:00:00","Timezone normalized to UTC")
        do ..Assert(detail.lotes.%Get(0).ImporteTotalSinImpuestos="100.12345678","Eight decimal places preserved")
        do ..Assert(r.Adjudicatarios.%Size()=2,"All co-winners preserved")
        do ..Assert(r.ClaveLote'="","Known lot linked")
        do ..Assert(unknown.IdLote="NO_EXISTE","Unknown source lot identifier preserved")
        do ..Assert(unknown.%GetTypeOf("ClaveLote")="null","Unknown lot not invented")
        do ..Assert(unknown.%GetTypeOf("VariacionPresupuestoPorcentaje")="null","Unknown budget not compared")
        do ..Assert(r.%GetTypeOf("OfertasAnormalmenteBajas")="boolean", "Explicit false retained")
        do ..Assert('r.OfertasAnormalmenteBajas,"False not converted to true")
        do ..Assert(unknown.%GetTypeOf("OfertasAnormalmenteBajas")="null","Missing is distinct from false")
        do ..Assert(detail.riesgo.caracteristicas.ResultadosComparables=1,"Only the identified EUR lot is comparable")
        do ..Assert(detail.riesgo.caracteristicas.ResultadosConIndicadorBajas=1,"Missing indicator is not an observed negative")
        do ..Assert(detail.riesgo.puntuacion=45,"Single offer and near-budget rules retain their weights")
        do ..Assert(detail.riesgo.nivel="media","Native risk level follows the score")
        do ..Assert(detail.riesgo.indicadoresActivados=2,"False and missing indicators do not raise alerts")
        set replay=..Event("2024-01-01T10:00:00+01:00",body)
        do ..Assert(replay.duplicate=1,"Identical source event is idempotent")
        set conflict=0
        try { do ..Event("2024-01-01T10:00:00+01:00","") } catch ex { set conflict=(+ex.Code=409) }
        do ..Assert(conflict,"Conflicting equal timestamps are rejected")
        set older=..Event("2023-12-01T09:00:00Z","")
        do ..Assert(older.older=1,"Older source archived without replacing current children")
        set detail=##class(Inquisidor.API.Expedientes).Detail("urn:test:native",0)
        do ..Assert(detail.resultados.%Size()=2,"Older event keeps current results")
        set newer=..Event("2024-01-02T09:00:00Z","")
        do ..Assert(newer.applied=1,"New source applied")
        set detail=##class(Inquisidor.API.Expedientes).Detail("urn:test:native",0)
        do ..Assert(detail.resultados.%Size()=0,"Replacement removes obsolete results and co-winners")
        set deleted=..Event("2024-01-02T09:00:00Z","",1)
        do ..Assert(deleted.applied=1,"Tombstone wins an equal timestamp")
        set detail=##class(Inquisidor.API.Expedientes).Detail("urn:test:native",0)
        do ..Assert(detail.expediente.Anulado,"Tombstone marks current source cancelled")
        do ..Assert(detail.riesgo.nivel="no_aplica","Cancelled source has no current risk score")
        do ..Assert(detail.versiones.%Size()=4,"All distinct events retained")
        trollback 1
    } catch ex { trollback 1 throw ex }
}
ClassMethod Run() As %Status
{
    if $system.Util.GetEnviron("INQUISIDOR_IMPORT_TESTS")'="1" { quit $system.Status.Error(5001,"Disposable test instance only") }
    try {
        do ..Assert(..Count("Expediente")=304,"Current source identifiers")
        do ..Assert(..Count("VersionExpediente")=310,"All 310 source events are archived")
        do ..Assert(..Count("Lote")=210,"All current lots")
        do ..Assert(..Count("ResultadoAdjudicacion")=236,"All current award results")
        do ..Assert(..Count("Adjudicatario")=226,"All current winners")
        $$$ThrowOnError(..EmbeddedDownload())
        set response=..API("awarded",{"filtros":{"titulo":"suministro"}})
        do ..Assert(response.status=200,"Native award search")
        do ..Assert(response.body.%Size()>0,"Award search finds the small fixture")
        set id=response.body.%Get(0).idExpediente,context=..API("reviewDetail",{"id":(id)})
        do ..Assert(context.status=200,"Native review context")
        set edition=$select($isobject(context.body.revision):context.body.revision.numeroEdicion,1:0)
        set request={"id":(id),"huellaOrigen":(context.body.huellaOrigen),"versionCaracteristicas":(context.body.versionCaracteristicas),"numeroEdicion":(edition),"requiereRevision":false,"comentarios":"Native regression check","autor":"untrusted-client"}
        set saved=..API("saveReview",request)
        do ..Assert(saved.status=200,"Save a negative human label")
        do ..Assert(saved.body.revision.%GetTypeOf("requiereRevision")="boolean","Explicit false stays boolean")
        do ..Assert('saved.body.revision.requiereRevision,"Negative human label stays false")
        do ..Assert(saved.body.revision.autor="native-reviewer","Author comes from the authenticated context")
        do ..Assert(saved.body.etiquetaEntrenamiento,"A negative label is eligible")
        do ..Assert(saved.body.riesgo.prediccion.estado="no_solicitada","Human review does not request model predictions")
        set stale=..API("saveReview",request)
        do ..Assert(stale.status=409,"Concurrent review cannot be overwritten")
        set request.numeroEdicion=saved.body.revision.numeroEdicion
        do request.%Set("requiereRevision","","null")
        set pending=..API("saveReview",request)
        do ..Assert(pending.status=200,"Withdraw a label")
        do ..Assert(pending.body.revision.%GetTypeOf("requiereRevision")="null","Pending is not a negative label")
        do ..Assert('pending.body.etiquetaEntrenamiento,"Pending does not train")
        set detail=..API("detail",{"id":(id)})
        do ..Assert(detail.status=200,"Native detail")
        do ..Assert(detail.body.resultados.%Size()>0,"Detail has award results")
        for i=0:1:detail.body.versiones.%Size()-1 { do ..Assert('detail.body.versiones.%Get(i).%IsDefined("ArchivoOrigen"),"Server paths are not exposed") }
        set queue=..API("reviewQueue",{"estado":"todas","tamanoPagina":10})
        do ..Assert(queue.status=200,"Native paginated review queue")
        do ..Assert(queue.body.items.%Size()<=10,"Server pagination")
        set years=..API("years",{})
        do ..Assert(years.status=200,"Native year lookup")
        set dashboard=..API("dashboard",{"filtros":[2023,2024]})
        do ..Assert(dashboard.status=200,"Native dashboard statistics")
        set invalid=..API("awarded",{"filtros":{"cpvs":"invalid"}})
        do ..Assert(invalid.status=400,"Invalid filters are rejected")
        set rs=##class(Inquisidor.Util.Native).SQL("SELECT COUNT(*) AS N FROM Inquisidor_Riesgo.Analisis")
        do rs.%Next()
        do ..Assert(rs.%Get("N")=304,"Every current entry has an assessment")
        do ..EdgeCases()
        do ..Assert(..Count("Expediente")=304,"Synthetic cases are rolled back")
        do ..Assert(..Count("VersionExpediente")=310,"Synthetic versions are rolled back")
        write !,"NATIVE_IMPORT_API_REVIEWS=OK",!
        return $$$OK
    } catch ex { do $system.Status.DisplayError(ex.AsStatus()) return ex.AsStatus() }
}
}
