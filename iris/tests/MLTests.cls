/// ObjectScript tests exercise real interoperability hosts, without Python ML code.
Class Inquisidor.Tests.MLTests Extends %RegisteredObject
{
ClassMethod Assert(pCondition As %Boolean, pMessage As %String)
{
    if 'pCondition { $$$ThrowStatus($SYSTEM.Status.Error(5001,pMessage)) }
}
ClassMethod Seed()
{
    tstart
    for i=0:1:199 {
        set id="urn:ml:test:"_i,stamp=$zdate(67000+i,3)_"T12:00:00Z"
        set e=##class(Inquisidor.Object.Expediente).%New(),e.IdLicitacion=id,e.NumeroExpediente="EXP-"_i,e.Huella="hash",e.Anulado=0,e.ContratanteNIF="P000000A"
        $$$ThrowOnError(e.%Save())
        set a=##class(Inquisidor.Riesgo.Analisis).%New(),a.IdExpediente=id,a.HuellaOrigen="hash",a.VersionCaracteristicas="1.0",a.EvaluadoUTC=stamp,a.Activo=1,a.NumeroResultados=1,a.NumeroLotes=1,a.MinimoOfertas=$select(i#2:1,1:4),a.FraccionOfertaUnica=i#2
        $$$ThrowOnError(a.%Save())
        set r=##class(Inquisidor.Riesgo.Revision).%New(),r.IdExpediente=id,r.HuellaOrigen="hash",r.VersionCaracteristicas="1.0",r.RequiereRevision=i#2,r.NumeroEdicion=1,r.Autor="reviewer",r.FechaRevisionUTC=stamp,r.Notas="Synthetic test only"
        $$$ThrowOnError(r.%Save())
    }
    tcommit
}
ClassMethod Run() As %Status
{
    if $system.Util.GetEnviron("INQUISIDOR_IMPORT_TESTS")'="1" { quit $SYSTEM.Status.Error(5001,"Disposable container only") }
    set started=0,level=$tlevel
    try {
        set data=##class(Inquisidor.Riesgo.DatosML).Prepare(.rows)
        do ..Assert('data.apto,"Empty dataset must be blocked")
        set response=##class(Inquisidor.Riesgo.ServicioML).Handle("mlTrain",{},"alice",.queued)
        do ..Assert(response.status=403,"Non-admin must not train")
        set response=##class(Inquisidor.Riesgo.ServicioML).Handle("mlTrain",{},"superuser",.queued)
        do ..Assert(response.status=409,"Insufficient data must be blocked")
        do ..Seed()
        set data=##class(Inquisidor.Riesgo.DatosML).Prepare(.rows)
        do ..Assert(data.apto,"200 balanced independent groups must pass: "_data.%ToJSON())
        do ..Assert(data.entrenamiento.total=140,"Temporal training count")
        do ..Assert(data.validacion.total=60,"Temporal validation count")
        tstart
        do ##class(Inquisidor.Riesgo.GestorML).SQL("UPDATE Inquisidor_Object.Expediente SET NumeroExpediente='SAME-RELATED-TENDER'")
        set duplicate=##class(Inquisidor.Riesgo.DatosML).Prepare(.excluded)
        do ..Assert('duplicate.apto,"Related groups crossing the temporal boundary must be purged")
        do ..Assert(duplicate.purgadasPorGrupo=200,"Every related duplicate is excluded")
        trollback 1
        tstart
        do ##class(Inquisidor.Riesgo.GestorML).SQL("UPDATE Inquisidor_Riesgo.Revision SET RequiereRevision=0")
        set unbalanced=##class(Inquisidor.Riesgo.DatosML).Prepare(.excluded)
        do ..Assert('unbalanced.apto,"A single human-label class cannot train")
        trollback 1
        do ..Assert(##class(Inquisidor.Riesgo.MetricasML).Wilson(30,30)>0.8,"Wilson lower bound")
        do ..Assert(##class(Inquisidor.Riesgo.MetricasML).Gates({}).%Size()>0,"Missing validation metrics must fail")
        set predictions=[]
        for i=0:1:59 { do predictions.%Push({"y":(i#2),"pred":(i#2),"prob":($select(i#2:0.9,1:0.1))}) }
        set metrics=##class(Inquisidor.Riesgo.MetricasML).Calculate(predictions)
        do ..Assert(metrics.auc=1,"Perfect AUC")
        do ..Assert(metrics.vp=30,"Confusion matrix")
        do ..Assert(metrics.brier>0.0099,"Brier")
        do ..Assert(metrics.brier<0.0101,"Brier upper bound")
        do ..Assert(##class(Inquisidor.Riesgo.MetricasML).Gates(metrics).%Size()=0,"Good held-out predictions pass quality")
        set tied=##class(Inquisidor.Riesgo.MetricasML).Calculate([{"y":0,"pred":0,"prob":0.5},{"y":1,"pred":0,"prob":0.5}])
        do ..Assert(tied.auc=0.5,"Tied AUC")
        do ..Assert(##class(Inquisidor.Riesgo.MetricasML).Gates(tied).%Size()>0,"Poor and undersized validation fails")
        set current=$namespace
        $$$ThrowOnError(##class(%EnsembleMgr).EnableNamespace(current))
        $$$ThrowOnError(##class(Ens.Director).StartProduction("Inquisidor.Tests.MLProduction"))
        set started=1
        set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlStatus",{},"alice")
        do ..Assert(response.status=200,"Status must traverse the real production: "_response.%ToJSON())
        do ..Assert(response.body.datos.apto,"Production status must expose balanced labels")
        do ..Assert(response.body.%GetTypeOf("puedeGestionar")="boolean","API boolean contract")
        do ..Assert('response.body.puedeGestionar,"Ordinary users only inspect")
        set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlTrain",{},"superuser")
        do ..Assert(response.status=200,"Training submission must traverse production: "_response.%ToJSON())
        set id=response.body.id
        for i=1:1:1200 {
            set rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT Estado FROM Inquisidor_Riesgo.EjecucionML WHERE IdEjecucion=?",id)
            do rs.%Next()
            set state=rs.%Get("Estado")
            quit:(state="completado")!(state="error")
            hang 0.5
        }
        do ..Assert((state="completado")!(state="error"),"Native operation must complete or report an error")
        set run=##class(Inquisidor.Riesgo.GestorML).Open(id)
        if state="error" {
            set rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT Detalle FROM Inquisidor_Riesgo.EventoML WHERE IdEjecucion=? AND Accion='error_ejecucion'",id)
            do rs.%Next()
            set detail=rs.%Get("Detalle")
            if $system.Util.GetEnviron("INQUISIDOR_REQUIRE_AUTOML")="1" { do ..Assert(0,"AutoML training must succeed: "_detail) }
            do ..Assert($zconvert(detail,"L")["not available","Unexpected native training error: "_detail)
            write "NATIVE_ML_PROVIDER_UNAVAILABLE=",detail,!
        } else {
            set report={}.%FromJSON(run.Informe)
            do ..Assert(report.metricas.casos=60,"Every held-out prediction must be evaluated")
            do ..Assert(run.Proceso'=$job,"Training must run in ML_Motor, outside the requesting process")
            do ..Assert(##class(Inquisidor.Riesgo.GestorML).Reasons(run).%Size()=0,"Real trained model must pass activation gates: "_##class(Inquisidor.Riesgo.GestorML).Reasons(run).%ToJSON())
            set nativeChecks=##class(Inquisidor.Riesgo.MetricasML).NativeGates(report.metricasNativas,60)
            do ..Assert(nativeChecks.%Size()=0,"Native metrics must pass all quality gates")
            set badNative=[].%FromJSON(report.metricasNativas.%ToJSON())
            for n=0:1:badNative.%Size()-1 {
                set item=badNative.%Get(n)
                if (item.clase=1)&(item.metrica="Precision") { set item.valor=0 }
            }
            do ..Assert(##class(Inquisidor.Riesgo.MetricasML).NativeGates(badNative,60).%Size()>0,"Poor native precision must block activation")
            do ..Assert(##class(Inquisidor.Riesgo.MetricasML).NativeGates(report.metricasNativas,61).%Size()>0,"Incomplete native support must block activation")
            set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlActivate",{"id":(id),"numeroEdicion":0},"superuser")
            do ..Assert(response.status=200,"Real model must activate through production: "_response.%ToJSON())
            set live=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlStatus",{"incluirDatos":false},"alice")
            do ..Assert(live.body.activa.id=id,"Status exposes the selected model")
            do ..Assert(live.body.activa.aptoActivacion,"Active model still passes all gates")
            for label=0:1:1 {
                set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlPredict",{"id":("urn:ml:test:"_(198+label)),"huella":"hash","version":"1.0"},"alice")
                do ..Assert(response.status=200,"Prediction traverses production")
                do ..Assert(response.body.estado="disponible","Native prediction must be available: "_response.%ToJSON())
                do ..Assert(response.body.requiereRevision=label,"Native prediction class")
                do ..Assert(response.body.%GetTypeOf("requiereRevision")="boolean","Prediction boolean contract")
            }
            set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlDeactivate",{"numeroEdicion":1},"superuser")
            do ..Assert(response.status=200,"Explicit deactivation through production")
            set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlPredict",{"id":"urn:ml:test:199","huella":"hash","version":"1.0"},"alice")
            do ..Assert(response.body.estado="no_configurado","Deactivated model cannot infer")
            set rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT PROVIDER,MODEL_TYPE FROM INFORMATION_SCHEMA.ML_TRAINED_MODELS WHERE MODEL_NAME=? AND TRAINED_MODEL_NAME=?",run.Modelo,run.Entrenado)
            do ..Assert(rs.%Next(),"Native trained artifact must exist")
            set provider=rs.%Get("PROVIDER"),modelType=rs.%Get("MODEL_TYPE")
            do ..Assert($zconvert(provider,"U")["AUTOML","Native provider must be AutoML")
        }
        set cfg=##class(Inquisidor.Riesgo.GestorML).Config()
        do ..Assert(cfg.idActiva="","Training must never activate automatically")
        set frozen=##class(Inquisidor.Riesgo.DatosML).Digest(id)
        do ..Assert(frozen=run.HuellaDatos,"Frozen sample digest")
        do ..Assert(##class(Inquisidor.Riesgo.DatosML).Changed(id)=0,"Frozen labels initially unchanged")
        if state="error" {
            set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlActivate",{"id":(id),"numeroEdicion":0},"superuser")
            do ..Assert(response.status=409,"Missing native trained artifact must block activation")
        }
        if state="completado" {
            set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlActivate",{"id":(id),"numeroEdicion":2},"superuser")
            do ..Assert(response.status=200,"Reactivation uses the real trained artifact")
        }
        tstart
        set rs=##class(Inquisidor.Riesgo.GestorML).SQL("SELECT TOP 1 IdRevision FROM Inquisidor_Riesgo.MuestraML WHERE IdEjecucion=?",id)
        do rs.%Next()
        set rid=rs.%Get("IdRevision")
        do ##class(Inquisidor.Riesgo.GestorML).InvalidateReview(rid,"reviewer")
        tcommit
        set cfg=##class(Inquisidor.Riesgo.GestorML).Config()
        do ..Assert(cfg.idActiva="","Corrected review must deactivate selected model")
        set response=##class(Inquisidor.Riesgo.ServicioML).Dispatch("mlDeactivate",{"numeroEdicion":(cfg.numeroEdicion-1)},"superuser")
        do ..Assert(response.status=409,"Stale model configuration cannot overwrite a concurrent change")
        do ##class(Inquisidor.Riesgo.GestorML).SQL("UPDATE Inquisidor_Riesgo.Revision SET NumeroEdicion=2 WHERE ID=?",rid)
        do ..Assert(##class(Inquisidor.Riesgo.DatosML).Changed(id)=1,"Changed label edition detected")
        do ..Assert(##class(Inquisidor.Riesgo.GestorML).Reasons(run).%Size()>0,"Corrected labels block reuse")
        do ##class(Inquisidor.Riesgo.GestorML).SQL("UPDATE Inquisidor_Riesgo.MuestraML SET NumeroLotes=99 WHERE IdEjecucion=?",id)
        do ..Assert(##class(Inquisidor.Riesgo.DatosML).Digest(id)'=frozen,"Tampered feature snapshot detected")
        if state="completado" {
            write !,"NATIVE_ML_RESULT_JSON=",{"sintetico":true,"fechaUTC":(##class(Inquisidor.Riesgo.GestorML).Now()),"versionIRIS":($zversion),"entrenamiento":140,"validacion":60,"ejecucion":(id),"modelo":(run.Modelo),"entrenado":(run.Entrenado),"proveedor":(provider),"tipoModelo":(modelType),"metricas":(report.metricas),"metricasNativas":(report.metricasNativas),"activacion":true,"inferencia":true,"desactivacion":true,"reactivacion":true,"retiradaPorEtiqueta":true,"integridadMuestras":true}.%ToJSON(),!
        }
        $$$ThrowOnError(##class(Ens.Director).StopProduction())
        write "NATIVE_ML_TESTS=OK",!
        return $$$OK
    } catch ex {
        if $tlevel>level { trollback 1 }
        if started { do ##class(Ens.Director).StopProduction() }
        do $SYSTEM.Status.DisplayError(ex.AsStatus())
        return ex.AsStatus()
    }
}
}
