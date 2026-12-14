/// REST facade: every ML request goes through the interoperability production.
Class Inquisidor.Riesgo.ServicioML Extends %RegisteredObject
{
ClassMethod Dispatch(pAction As %String, pPayload As %DynamicObject, pActor As %String) As %DynamicObject
{
    try {
        $$$ThrowOnError(##class(Ens.Director).CreateBusinessService("ML_API",.service))
        $$$ThrowOnError(service.Submit(pAction,pPayload,pActor,.response))
        return {}.%FromJSON(response.Cuerpo)
    } catch ex {
        return {"status":503,"body":{"error":"El servicio de modelos no está disponible. Comprueba los componentes IntegratedML de la producción."}}
    }
}

ClassMethod Reject(pCode As %Integer, pMessage As %String)
{
    set ex=##class(%Exception.General).%New(pMessage)
    set ex.Code=pCode
    throw ex
}

ClassMethod Admin(pActor As %String) As %Boolean
{
    set allowed=$zconvert($system.Util.GetEnviron("INQUISIDOR_RISK_ML_ADMINS"),"L")
    if allowed="" { set allowed="superuser" }
    set found=0
    for i=1:1:$length(allowed,",") {
        if $zstrip($piece(allowed,",",i),"<>W")=$zconvert(pActor,"L") { set found=1 quit }
    }
    quit found
}

ClassMethod Handle(pAction As %String, pPayload As %DynamicObject, pActor As %String, Output pQueued As %String) As %DynamicObject
{
    set pQueued="",locked=0,level=$tlevel
    try {
        if (pActor="")!($zconvert(pActor,"L")["unknownuser") { do ..Reject(401,"Es necesario identificarse.") }
        if pAction="mlStatus" {
            if pPayload.%IsDefined("incluirDatos"),pPayload.%GetTypeOf("incluirDatos")'="boolean" { do ..Reject(400,"incluirDatos debe ser booleano.") }
            set body=##class(Inquisidor.Riesgo.GestorML).Status(pActor,pPayload.%Get("incluirDatos",1))
        } elseif pAction="mlPredict" {
            set body=##class(Inquisidor.Riesgo.GestorML).Predict(pPayload)
        } else {
            if '..Admin(pActor) { do ..Reject(403,"Solo los responsables del modelo pueden realizar esta operación.") }
            if '##class(Inquisidor.Riesgo.GestorML).Acquire() { do ..Reject(409,"Hay otra operación sobre el modelo. Vuelve a intentarlo.") }
            set locked=1
            if pAction="mlTrain" {
                set body=##class(Inquisidor.Riesgo.GestorML).Start(pActor)
                set pQueued=body.id
            } elseif pAction="mlActivate" {
                set body=##class(Inquisidor.Riesgo.GestorML).Activate(pPayload,pActor)
            } elseif pAction="mlDeactivate" {
                do ##class(Inquisidor.Riesgo.GestorML).CheckEdition(pPayload)
                tstart
                set cfg=##class(Inquisidor.Riesgo.GestorML).Config(),old=cfg.idActiva
                do ##class(Inquisidor.Riesgo.GestorML).SetConfig("",pActor)
                do ##class(Inquisidor.Riesgo.GestorML).Event("desactivado",pActor,old)
                tcommit
                set body={"desactivado":true}
            } elseif pAction="mlRecover" {
                set run=##class(Inquisidor.Riesgo.GestorML).Open(pPayload.%Get("id"))
                if '##class(Inquisidor.Riesgo.GestorML).Recoverable(run) { do ..Reject(409,"La ejecución sigue activa o no se puede recuperar todavía.") }
                set run.Estado="interrumpido",run.ActualizadoUTC=##class(Inquisidor.Riesgo.GestorML).Now()
                $$$ThrowOnError(run.%Save())
                do ##class(Inquisidor.Riesgo.GestorML).Event("interrumpido",pActor,run.IdEjecucion)
                set body={"interrumpido":true}
            } else { do ..Reject(400,"Operación no válida.") }
        }
        if locked { do ##class(Inquisidor.Riesgo.GestorML).Release() }
        return {"status":200,"body":(body)}
    } catch ex {
        if $tlevel>level { trollback 1 }
        if locked { do ##class(Inquisidor.Riesgo.GestorML).Release() }
        set code=+ex.Code
        if (code<400)!(code>499) { set code=500 }
        set message=$select(code=500:"No se ha podido completar la operación del modelo.",1:ex.Name)
        return {"status":(code),"body":{"error":(message)}}
    }
}

ClassMethod Prediction(pSource As %String, pHash As %String, pVersion As %String) As %String
{
    set payload={"id":(pSource),"huella":(pHash),"version":(pVersion)}
    set response=..Dispatch("mlPredict",payload,$username)
    if response.status'=200 { quit {"estado":"no_disponible","modelo":null,"probabilidad":null}.%ToJSON() }
    quit response.body.%ToJSON()
}
}
