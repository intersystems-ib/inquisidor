/// External CPV catalogue; safe to repeat without replacing existing objects.
Class Inquisidor.Setup.CPV Extends %RegisteredObject
{
ClassMethod Install(pRequireFile As %Boolean = 1) As %Status
{
    try {
        if $SYSTEM.SQL.Schema.TableExists("Inquisidor_Object.CPV") { return $$$OK }
        if pRequireFile,'##class(%File).Exists("/iris-shared/cpv/codes.csv") {
            $$$ThrowStatus($SYSTEM.Status.Error(5001,"Falta el catálogo /iris-shared/cpv/codes.csv"))
        }
        // The server can already exist when a previous installation was interrupted.
        set stmt=##class(%SQL.Statement).%New()
        set serverSC=stmt.%Prepare("CREATE FOREIGN SERVER Inquisidor.CPVDir FOREIGN DATA WRAPPER CSV HOST '/iris-shared/cpv'")
        if $$$ISOK(serverSC) { set rs=stmt.%Execute() }
        set stmt=##class(%SQL.Statement).%New()
        $$$ThrowOnError(stmt.%Prepare("CREATE FOREIGN TABLE Inquisidor_Object.CPV (code VARCHAR(15), description VARCHAR(500)) SERVER Inquisidor.CPVDir FILE 'codes.csv'"))
        set rs=stmt.%Execute()
        if rs.%SQLCODE<0 { $$$ThrowStatus($SYSTEM.Status.Error(5001,rs.%Message)) }
        return $$$OK
    } catch ex { return ex.AsStatus() }
}
}
