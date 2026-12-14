/// Serialize only imports affecting the same source entry.
Class Inquisidor.Util.ImportLock Extends %RegisteredObject
{

ClassMethod Acquire(pId As %String) As %Boolean
{
    lock +^InquisidorImportLock(pId):30
    quit $test
}

ClassMethod Release(pId As %String)
{
    lock -^InquisidorImportLock(pId)
}

}
