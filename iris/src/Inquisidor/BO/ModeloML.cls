/// Native IntegratedML execution is visible in production messages and event log.
Class Inquisidor.BO.ModeloML Extends Ens.BusinessOperation
{
Parameter INVOCATION = "Queue";
Method Train(pRequest As Inquisidor.Msg.MLRequest, Output pResponse As Inquisidor.Msg.MLResponse) As %Status
{
    set sc=##class(Inquisidor.Riesgo.GestorML).Run(pRequest.Cuerpo)
    if $$$ISERR(sc) { $$$LOGERROR($SYSTEM.Status.GetErrorText(sc)) }
    quit sc
}
XData MessageMap
{
<MapItems><MapItem MessageType="Inquisidor.Msg.MLRequest"><Method>Train</Method></MapItem></MapItems>
}
}
