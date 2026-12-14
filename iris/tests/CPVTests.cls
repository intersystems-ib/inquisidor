/// Requires the small CPV catalogue only; never reads the tender input directory.
Class Inquisidor.Tests.CPVTests Extends %RegisteredObject
{
ClassMethod Run() As %Status
{
    if $system.Util.GetEnviron("INQUISIDOR_IMPORT_TESTS")'="1" { quit $system.Status.Error(5001,"Disposable test instance only") }
    try {
        $$$ThrowOnError(##class(Inquisidor.Setup.CPV).Install())
        $$$ThrowOnError(##class(Inquisidor.Setup.CPV).Install())
        set response={}.%FromJSON(##class(Inquisidor.API.Expedientes).DispatchStream("cpvs","{""filter"":""4800""}"))
        if (response.status'=200)!(response.body.%Size()=0) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"4800 lookup failed")) }
        for i=0:1:response.body.%Size()-1 {
            set row=response.body.%Get(i)
            if ($extract(row.Code,1,4)'="4800")!(row.%GetTypeOf("Code")'="string")!(row.Description="") { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Invalid CPV result")) }
        }
        set response={}.%FromJSON(##class(Inquisidor.API.Expedientes).DispatchStream("cpvs","{""filter"":""0300""}"))
        if (response.status'=200)!(response.body.%Size()=0) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Leading-zero lookup failed")) }
        if response.body.%Get(0).Code'="03000000" { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Leading zero was lost")) }
        set response={}.%FromJSON(##class(Inquisidor.API.Expedientes).DispatchStream("cpvs","{""filter"":""99999999""}"))
        if (response.status'=200)!(response.body.%Size()'=0) { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Unknown CPV must return an empty array")) }
        for payload="{""filter"":""480000000""}","{""filter"":""48%""}","{""filter"":4800}" {
            set response={}.%FromJSON(##class(Inquisidor.API.Expedientes).DispatchStream("cpvs",payload))
            if response.status'=400 { $$$ThrowStatus($SYSTEM.Status.Error(5001,"Invalid CPV prefix was accepted")) }
        }
        write !,"CPV_TESTS=OK",!
        return $$$OK
    } catch ex { return ex.AsStatus() }
}
}
