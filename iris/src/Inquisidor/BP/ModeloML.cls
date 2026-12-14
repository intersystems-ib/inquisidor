/// Orchestrates controls and queues long native training without blocking REST.
Class Inquisidor.BP.ModeloML Extends Ens.BusinessProcess
{
Method OnRequest(pRequest As Inquisidor.Msg.MLRequest, Output pResponse As Inquisidor.Msg.MLResponse) As %Status
{
    try {
        set result=##class(Inquisidor.Riesgo.ServicioML).Handle(pRequest.Accion,{}.%FromJSON(pRequest.Cuerpo),pRequest.Actor,.queued)
        if queued'="" {
            set work=##class(Inquisidor.Msg.MLRequest).%New()
            set work.Accion="entrenar",work.Actor=pRequest.Actor,work.Cuerpo=queued
            set sc=..SendRequestAsync("ML_Motor",work,0)
            if $$$ISERR(sc) {
                do ##class(Inquisidor.Riesgo.GestorML).Fail(queued,$SYSTEM.Status.GetErrorText(sc))
                $$$ThrowOnError(sc)
            }
        }
        set pResponse=##class(Inquisidor.Msg.MLResponse).%New()
        set pResponse.Cuerpo=##class(%Stream.GlobalCharacter).%New()
        do result.%ToJSON(pResponse.Cuerpo)
        return $$$OK
    } catch ex {
        $$$LOGERROR(ex.DisplayString())
        return ex.AsStatus()
    }
}
}
