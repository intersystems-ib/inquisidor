/// Shared native SQL, exact JSON values, streams and source fingerprints.
Class Inquisidor.Util.Native Extends %RegisteredObject
{
ClassMethod SQL(pSQL As %String, pArgs...) As %SQL.StatementResult
{
    set stmt=##class(%SQL.Statement).%New()
    $$$ThrowOnError(stmt.%Prepare(pSQL))
    set rs=stmt.%Execute(pArgs...)
    if rs.%SQLCODE<0 { $$$ThrowStatus($SYSTEM.Status.Error(5001,rs.%Message)) }
    quit rs
}
ClassMethod Error(pCode As %Integer, pMessage As %String)
{
    do ##class(Inquisidor.Riesgo.ServicioML).Reject(pCode,pMessage)
}
ClassMethod Save(pObject As %Persistent)
{
    $$$ThrowOnError(pObject.%Save())
}
ClassMethod Now() As %String
{
    quit ##class(Inquisidor.Riesgo.GestorML).Now()
}
ClassMethod Stream(pValue As %DynamicAbstractObject) As %Stream.TmpCharacter
{
    set stream=##class(%Stream.TmpCharacter).%New()
    do pValue.%ToJSON(stream),stream.Rewind()
    quit stream
}
ClassMethod Hash(pStream As %Stream.Object) As %String
{
    set bytes=##class(%Stream.TmpBinary).%New()
    do pStream.Rewind()
    while 'pStream.AtEnd { $$$ThrowOnError(bytes.Write($zconvert(pStream.Read(16000),"O","UTF8"))) }
    do bytes.Rewind(),pStream.Rewind()
    set hash=$system.Encryption.SHAHashStream(256,bytes,.sc)
    $$$ThrowOnError(sc)
    quit $zconvert($system.Encryption.ToHex(hash),"L")
}
ClassMethod Fields(pClass As %String) As %DynamicObject
{
    set fields={},rs=..SQL("SELECT Name,Type FROM %Dictionary.PropertyDefinition WHERE Parent=? ORDER BY Name",pClass)
    while rs.%Next() {
        set name=rs.%Get("Name"),type=rs.%Get("Type")
        if type["Stream" { continue }
        set kind=$select(type["Boolean":"boolean",type["Numeric":"decimal",type["Integer":"number",1:"string")
        do fields.%Set(name,kind)
    }
    quit fields
}
ClassMethod Record(pResult As %SQL.StatementResult, pFields As %DynamicObject) As %DynamicObject
{
    set obj={},it=pFields.%GetIterator()
    while it.%GetNext(.name,.kind) {
        set value=pResult.%Get(name)
        if value="" { do obj.%Set(name,"","null") } elseif kind="boolean" { do obj.%Set(name,+value,"boolean") } elseif kind="number" { do obj.%Set(name,+value,"number") } else { do obj.%Set(name,value,"string") }
    }
    quit obj
}
ClassMethod Rows(pClass As %String, pWhere As %String = "", pOrder As %String = "", pArgs...) As %DynamicArray
{
    // Only server-owned class/where/order fragments are passed to this helper.
    set fields=..Fields(pClass),table=$replace(pClass,"Inquisidor.Object.","Inquisidor_Object.")
    set table=$replace(table,"Inquisidor.Riesgo.","Inquisidor_Riesgo.")
    set rs=..SQL("SELECT * FROM "_table_$select(pWhere="":"",1:" WHERE "_pWhere)_$select(pOrder="":"",1:" ORDER BY "_pOrder),pArgs...),rows=[]
    while rs.%Next() { do rows.%Push(..Record(rs,fields)) }
    quit rows
}
ClassMethod UTC(pValue As %String) As %String
{
    if pValue="" { quit "" }
    if pValue'?4N1"-"2N1"-"2N1"T"2N1":"2N1":"2N.E { do ..Error(400,"Fecha de origen no válida: "_pValue) }
    set local=$translate($extract(pValue,1,19),"T"," "),h=$zdatetimeh(local,3),tail=$extract(pValue,20,*),offset=0,fraction=""
    if $extract(tail,1)="." {
        set i=2
        while $extract(tail,i)?1N { set fraction=fraction_$extract(tail,i),i=i+1 }
        set tail=$extract(tail,i,*)
    }
    if tail'="Z" {
        if (tail'?1"+"2N1":"2N)&(tail'?1"-"2N1":"2N) { do ..Error(400,"La fecha de origen debe incluir zona horaria.") }
        set offset=((+$extract(tail,2,3)*60)+$extract(tail,5,6))*60
        if $extract(tail,1)="-" { set offset=0-offset }
    }
    set seconds=($piece(h,",")*86400)+$piece(h,",",2)-offset
    quit $translate($zdatetime((seconds\86400)_","_(seconds#86400),3,1)," ","T")_"."_$extract(fraction_"000000000000",1,12)_"Z"
}
ClassMethod Pattern(pText As %String) As %String
{
    quit "%"_$replace($replace($replace(pText,"!","!!"),"%","!%"),"_","!_")_"%"
}
}
