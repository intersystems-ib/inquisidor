param([string]$Image = 'inquisidor-automl:test')
$ErrorActionPreference = 'Stop'
$workspacePath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$testName = 'inquisidor-native-tests-' + [guid]::NewGuid().ToString('N').Substring(0, 10)
$zipPath = Join-Path ([IO.Path]::GetTempPath()) ($testName + '.zip')
$containerId = $null
function Invoke-Docker {
    param([string[]]$DockerArguments)
    $result = & docker @DockerArguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw ($result -join "`n") }
    return ($result -join "`n")
}
function Invoke-IRIS {
    param([string]$Script, [string]$Marker)
    $output = $Script | & docker exec -i $testName iris session IRIS 2>&1
    $exitCode = $LASTEXITCODE
    $text = $output -join "`n"
    if ($exitCode -ne 0 -or $text -notmatch "(?m)^$Marker=1\r?`$") { throw $text }
    return $text
}
try {
    # Only this small example is compressed. The user's input directory is never mounted.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, (Join-Path $workspacePath 'iris/shared/example/example.atom'), 'example.atom') | Out-Null
    } finally { $archive.Dispose() }
    $containerId = Invoke-Docker -DockerArguments @('run','--pull=never','-d','--name',$testName,'--network','none','--memory','4g','--cpus','2','-e','INQUISIDOR_IMPORT_TESTS=1','--tmpfs','/iris-shared:rw,uid=51773,gid=51773,mode=0770','--mount',"type=bind,source=$workspacePath/iris/src,target=/workspace/iris/src,readonly",'--mount',"type=bind,source=$workspacePath/iris/tests,target=/workspace/iris/tests,readonly",'--mount',"type=bind,source=$workspacePath/iris/shared/example,target=/fixture,readonly",'--mount',"type=bind,source=$workspacePath/iris/shared/cpv,target=/iris-shared/cpv,readonly",$Image)
    if ($containerId -notmatch '^[a-f0-9]{64}$') { throw 'Unexpected container identifier' }
    $ready = $false
    for ($attempt = 0; $attempt -lt 90; $attempt++) {
        $probe = "zn `"USER`"`nwrite `"NATIVE_READY`",!`nhalt`n" | & docker exec -i $testName iris session IRIS 2>&1
        if (($probe -join "`n") -match '(?m)^NATIVE_READY\r?$') { $ready = $true; break }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) { throw (Invoke-Docker -DockerArguments @('logs','--tail','30',$testName)) }
    Invoke-IRIS -Marker 'NATIVE_START' -Script @'
zn "USER"
set ok=$SYSTEM.Status.IsOK(##class(%EnsembleMgr).EnableNamespace("USER"))
set sc=$SYSTEM.OBJ.LoadDir("/workspace/iris/src/","ck",,1),ok=ok&$SYSTEM.Status.IsOK(sc)
set sc=$SYSTEM.OBJ.Load("/workspace/iris/tests/ImportTests.cls","ck"),ok=ok&$SYSTEM.Status.IsOK(sc)
set sc=$SYSTEM.OBJ.Load("/workspace/iris/tests/CPVTests.cls","ck"),ok=ok&$SYSTEM.Status.IsOK(sc)
if ok { set sc=##class(Inquisidor.Tests.CPVTests).Run(),ok=ok&$SYSTEM.Status.IsOK(sc) }
if ok { set sc=##class(Ens.Director).StartProduction("Inquisidor.Production"),ok=ok&$SYSTEM.Status.IsOK(sc) }
set ok=ok&##class(%File).DirectoryExists("/iris-shared/work/")
if ok { set sc=##class(%File).CopyFile("/fixture/example.atom","/iris-shared/in/example.atom"),ok=ok&$SYSTEM.Status.IsOK(sc) }
if ok { set sc=##class(Inquisidor.Tests.ImportTests).WaitForImport(),ok=ok&$SYSTEM.Status.IsOK(sc) }
write !,"NATIVE_START=",ok,!
halt
'@ | Out-Null
    # Transfer ASCII over stdin; Docker Desktop cannot reliably docker-cp into tmpfs.
    $zipBase64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($zipPath))
    $zipBase64 | & docker exec -i $testName sh -c 'base64 --decode --ignore-garbage > /iris-shared/work/replay.zip'
    if ($LASTEXITCODE -ne 0) { throw 'Could not deliver the small test ZIP' }
    Invoke-IRIS -Marker 'NATIVE_E2E' -Script @'
zn "USER"
set sc=##class(%File).Rename("/iris-shared/work/replay.zip","/iris-shared/in/replay.zip"),ok=$SYSTEM.Status.IsOK(sc)
if ok { set sc=##class(Inquisidor.Tests.ImportTests).WaitForImport(1),ok=ok&$SYSTEM.Status.IsOK(sc) }
if ok { set sc=##class(Inquisidor.Tests.ImportTests).Run(),ok=ok&$SYSTEM.Status.IsOK(sc) }
write !,"NATIVE_E2E=",ok,!
halt
'@
} finally {
    if ($containerId -match '^[a-f0-9]{64}$') { & docker rm -f $containerId | Out-Null }
    if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath }
}
