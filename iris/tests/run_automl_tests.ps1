param(
    [string]$Image = 'inquisidor-automl:test',
    [string]$ResultPath = (Join-Path $PSScriptRoot 'results/automl-e2e.json')
)
$ErrorActionPreference = 'Stop'
$workspacePath = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$testName = 'inquisidor-automl-tests-' + [guid]::NewGuid().ToString('N').Substring(0, 10)
$containerId = $null
function Invoke-Docker {
    param([string[]]$DockerArguments)
    $result = & docker @DockerArguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw ($result -join "`n") }
    return ($result -join "`n")
}
try {
    $containerId = Invoke-Docker -DockerArguments @('run','--pull=never','-d','--name',$testName,'--label','codex.inquisidor.automl-tests=true','--network','none','--memory','4g','--cpus','2','-e','INQUISIDOR_IMPORT_TESTS=1','-e','INQUISIDOR_REQUIRE_AUTOML=1','-e','ISC_DATA_DIRECTORY=/tmp/inquisidor-test-durable','-e','OMP_NUM_THREADS=2','-e','OPENBLAS_NUM_THREADS=2','--mount',"type=bind,source=$workspacePath,target=/workspace,readonly",$Image,'--check-caps','false','--ISCAgent','false','--after','/opt/irisapp/bin/automl-durable.sh')
    if ($containerId -notmatch '^[a-f0-9]{64}$') { throw 'Unexpected container identifier' }
    Write-Output "Instancia aislada: $testName"
    $ready = $false
    for ($attempt = 0; $attempt -lt 90; $attempt++) {
        $probe = "zn `"USER`"`nwrite `"AUTOML_READY`",!`nhalt`n" | & docker exec -i $testName iris session IRIS 2>&1
        if (($probe -join "`n") -match '(?m)^AUTOML_READY\r?$') { $ready = $true; break }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) { throw (Invoke-Docker -DockerArguments @('logs','--tail','30',$testName)) }
    # Also verify that the durable bootstrap can run repeatedly without changes.
    Invoke-Docker -DockerArguments @('exec',$testName,'/opt/irisapp/bin/automl-durable.sh') | Out-Null
    $script = @'
zn "USER"
set ok=1
set sc=$SYSTEM.OBJ.LoadDir("/workspace/iris/src/Inquisidor","ck",,1)
set ok=ok&$SYSTEM.Status.IsOK(sc)
set sc=$SYSTEM.OBJ.Load("/workspace/iris/tests/MLProduction.cls","ck")
set ok=ok&$SYSTEM.Status.IsOK(sc)
set sc=$SYSTEM.OBJ.Load("/workspace/iris/tests/MLTests.cls","ck")
set ok=ok&$SYSTEM.Status.IsOK(sc)
if ok { set sc=##class(Inquisidor.Tests.MLTests).Run() set ok=ok&$SYSTEM.Status.IsOK(sc) }
write !,"AUTOML_E2E_STATUS=",ok,!
halt
'@
    $output = $script | & docker exec -i $testName iris session IRIS 2>&1
    $exitCode = $LASTEXITCODE
    $outputText = $output -join "`n"
    if ($exitCode -ne 0 -or $outputText -notmatch '(?m)^AUTOML_E2E_STATUS=1\r?$') {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $ResultPath) | Out-Null
        $outputText | Set-Content -LiteralPath ([IO.Path]::ChangeExtension($ResultPath, '.log')) -Encoding utf8
        throw (($output | Select-Object -Last 20) -join "`n")
    }
    $match = [regex]::Match($outputText, '(?m)^NATIVE_ML_RESULT_JSON=(.+)\r?$')
    if (-not $match.Success) { throw 'Missing real AutoML validation and activation evidence' }
    $report = $match.Groups[1].Value | ConvertFrom-Json
    if (-not ($report.activacion -and $report.inferencia -and $report.desactivacion)) { throw 'Incomplete native lifecycle' }
    $version = Invoke-Docker -DockerArguments @('exec',$testName,'sh','-c','grep "^Version:" /usr/irissys/mgr/python/intersystems_iris_automl-*.dist-info/METADATA')
    $report | Add-Member -NotePropertyName paqueteAutoML -NotePropertyValue $version
    $report | Add-Member -NotePropertyName imagenDocker -NotePropertyValue $Image
    $imageId = Invoke-Docker -DockerArguments @('inspect','--format','{{.Image}}',$testName)
    $report | Add-Member -NotePropertyName idImagenDocker -NotePropertyValue $imageId
    $report | Add-Member -NotePropertyName modoDurable -NotePropertyValue $true
    $resultDirectory = Split-Path -Parent $ResultPath
    New-Item -ItemType Directory -Force -Path $resultDirectory | Out-Null
    $report | ConvertTo-Json -Depth 15 | Set-Content -LiteralPath $ResultPath -Encoding utf8
    $report | ConvertTo-Json -Depth 15
    Write-Output "AUTO_ML_END_TO_END=OK; evidencia: $ResultPath"
} finally {
    if ($containerId -match '^[a-f0-9]{64}$') { & docker rm -f $containerId | Out-Null }
}
