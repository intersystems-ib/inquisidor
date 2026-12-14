/// Entry point from the authenticated REST process. Actor is never read from JSON.
Class Inquisidor.BS.ModeloML Extends Ens.BusinessService
{
Method Submit(pAction As %String, pPayload As %DynamicObject, pActor As %String, Output pResponse As Inquisidor.Msg.MLResponse) As %Status
{
    set request=##class(Inquisidor.Msg.MLRequest).%New()
    set request.Accion=pAction,request.Actor=pActor,request.Cuerpo=pPayload.%ToJSON()
    quit ..SendRequestSync("ML_Coordinador",request,.pResponse,60)
}
}
