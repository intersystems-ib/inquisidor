Class Inquisidor.BS.EndpointREST Extends (%CSP.REST, Ens.BusinessService)
{

Parameter HandleCorsRequest = 0;

Parameter CHARSET = "utf-8";

Parameter CONVERTINPUTSTREAM = 1;

XData UrlMap [ XMLNamespace = "https://www.intersystems.com/urlmap" ]
{
<Routes>
    <Route Url="/mlStatus" Method="POST" Call="MLStatus" />
    <Route Url="/mlTrain" Method="POST" Call="MLTrain" />
    <Route Url="/mlActivate" Method="POST" Call="MLActivate" />
    <Route Url="/mlDeactivate" Method="POST" Call="MLDeactivate" />
    <Route Url="/mlRecover" Method="POST" Call="MLRecover" />
	<Route Url="/test" Method="GET" Call="Test" />
    <Route Url="/getTenders" Method="POST" Call="GetTenders" />
    <Route Url="/getExpediente" Method="GET" Call="GetExpediente" />
    <Route Url="/getRiskReviewQueue" Method="POST" Call="GetRiskReviewQueue" />
    <Route Url="/getRiskReview" Method="POST" Call="GetRiskReview" />
    <Route Url="/saveRiskReview" Method="POST" Call="SaveRiskReview" />
    <Route Url="/getStatistics" Method="POST" Call="GetStatistics" />
    <Route Url="/getDashboardStatistics" Method="POST" Call="GetDashboardStatistics" />
    <Route Url="/getWinners" Method="GET" Call="GetWinners" />
    <Route Url="/getContractors" Method="GET" Call="GetContractors" />
    <Route Url="/getStatisticsContractors" Method="POST" Call="GetStatisticsContractors" />
    <Route Url="/getYears" Method="GET" Call="GetYears" />
    <Route Url="/getCPV" Method="GET" Call="GetCPV" />
    <Route Url="/getPublished" Method="POST" Call="GetPublished" />
</Routes>
}

ClassMethod OnHandleCorsRequest(url As %String) As %Status
{
	set url = %request.GetCgiEnv("HTTP_REFERER")
    set origin = $p(url,"/",1,3) // origin = "http(s)://origin.com:port"

    // here you can check specific origins
    // otherway, it will allow all origins (useful while developing only)

	do %response.SetHeader("Access-Control-Allow-Credentials","true")
	do %response.SetHeader("Access-Control-Allow-Methods","GET,POST,PUT,DELETE,OPTIONS")
	do %response.SetHeader("Access-Control-Allow-Origin",origin)
	do %response.SetHeader("Access-Control-Allow-Headers","Access-Control-Allow-Origin, Origin, X-Requested-With, Content-Type, Accept, Authorization, Cache-Control")
	quit $$$OK
}

ClassMethod Test() As %Status
{
    Try {
        Do ##class(%REST.Impl).%SetContentType("application/json")
        If '##class(%REST.Impl).%CheckAccepts("application/json") Do ##class(%REST.Impl).%ReportRESTError(..#HTTP406NOTACCEPTABLE,$$$ERROR($$$RESTBadAccepts)) Quit
        
        Do ##class(%REST.Impl).%SetStatusCode("200")	
        
    } Catch (ex) {
        Do ##class(%REST.Impl).%SetStatusCode("400")
        return ex.DisplayString()
    }
    Quit $$$OK
}

/// Current normalized expedientes.
ClassMethod GetTenders() As %Status
{
    quit ..ExpedienteResponse("awarded")
}

ClassMethod GetExpediente() As %Status
{
    quit ..ExpedienteResponse("detail")
}

ClassMethod GetRiskReviewQueue() As %Status
{
    quit ..ExpedienteResponse("reviewQueue")
}

ClassMethod GetRiskReview() As %Status
{
    quit ..ExpedienteResponse("reviewDetail")
}

ClassMethod SaveRiskReview() As %Status
{
    quit ..ExpedienteResponse("saveReview")
}

ClassMethod MLStatus() As %Status
{
    quit ..ExpedienteResponse("mlStatus")
}

ClassMethod MLTrain() As %Status
{
    quit ..ExpedienteResponse("mlTrain")
}

ClassMethod MLActivate() As %Status
{
    quit ..ExpedienteResponse("mlActivate")
}

ClassMethod MLDeactivate() As %Status
{
    quit ..ExpedienteResponse("mlDeactivate")
}

ClassMethod MLRecover() As %Status
{
    quit ..ExpedienteResponse("mlRecover")
}

ClassMethod ExpedienteResponse(pAction As %String) As %Status
{
    try {
        set %response.ContentType="application/json"
        if pAction="detail" {
            set payload={}
            set payload.id=$get(%request.Data("id",1))
        } elseif pAction="years" {
            set payload={}
        } elseif (pAction="winners")!(pAction="contractors") {
            set payload={}
            set payload.filter=$get(%request.Data("filter",1))
        } else {
            try {
                set payload={}.%FromJSON(%request.Content)
            } catch parseError {
                set payload=""
            }
        }
        if $isobject(payload) {
            if $extract(pAction,1,2)="ml" {
                set envelope=##class(Inquisidor.Riesgo.ServicioML).Dispatch(pAction,payload,$username)
            } else {
                set envelope={}.%FromJSON(##class(Inquisidor.API.Expedientes).DispatchStream(pAction,payload.%ToJSON(),$username))
            }
        } else {
            set envelope={"status":400,"body":{"error":"El cuerpo de la petición debe ser JSON válido"}}
        }
        do ##class(%REST.Impl).%SetStatusCode(envelope.status)
        set stream=##class(%Stream.TmpCharacter).%New()
        do envelope.body.%ToJSON(stream)
        while 'stream.AtEnd { write stream.Read(16000) }
    } catch ex {
        do ##class(%REST.Impl).%SetStatusCode(500)
        $$$LOGERROR(ex.DisplayString())
        write {"error":"No se ha podido consultar el expediente. Vuelve a intentarlo."}.%ToJSON()
    }
    quit $$$OK
}

ClassMethod GetStatistics() As %Status
{
    quit ..ExpedienteResponse("statistics")
}

ClassMethod GetWinners() As %Status
{
    quit ..ExpedienteResponse("winners")
}

ClassMethod GetContractors() As %Status
{
    quit ..ExpedienteResponse("contractors")
}

ClassMethod GetYears() As %Status
{
    quit ..ExpedienteResponse("years")
}

ClassMethod GetStatisticsContractors() As %Status
{
    quit ..ExpedienteResponse("statisticsContractors")
}

ClassMethod GetCPV() As %Status
{
    Try {
        If '##class(%REST.Impl).%CheckAccepts("application/json") Do ##class(%REST.Impl).%ReportRESTError(..#HTTP406NOTACCEPTABLE,$$$ERROR($$$RESTBadAccepts)) Quit
        
        set filter = %request.Data("filter",1)
        set sql = 
            "SELECT code, description FROM Inquisidor_Object.CPV WHERE code like ?_'%'"

        set statement = ##class(%SQL.Statement).%New()
        $$$ThrowOnError(statement.%Prepare(sql))
        set rs = statement.%Execute(filter)
        
        
        set array = []
        while rs.%Next() {
            do array.%Push({"Code": (rs.%Get("code")), "Description": (rs.%Get("description"))})
        }
        set %response.Status = ..#HTTP200OK
        set tempStream = ##class(%Stream.TmpCharacter).%New()
        do array.%ToJSON(tempStream)
        write tempStream.Read()

    } Catch (ex) {
        Do ##class(%REST.Impl).%SetStatusCode("400")
        Do ##class(%REST.Impl).%WriteResponse(ex.DisplayString())
    }
    Quit $$$OK
}

ClassMethod GetDashboardStatistics() As %Status
{
    quit ..ExpedienteResponse("dashboard")
}

ClassMethod GetPublished() As %Status
{
    quit ..ExpedienteResponse("published")
}

}
