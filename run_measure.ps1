# run_measure.ps1 — run the measurement pipeline to completion, auto-resuming.
# The pipeline is checkpointed/resumable, so each (re)start continues from the cache.
# Run from YOUR terminal (it won't be reaped there):
#     powershell -ExecutionPolicy Bypass -File run_measure.ps1
$rs = "C:\Program Files\R\R-4.6.0\bin\Rscript.exe"
Set-Location $PSScriptRoot
$target = "data\processed\measures.csv"
while (-not (Test-Path $target)) {
    Write-Host "[$(Get-Date -Format HH:mm:ss)] (re)starting pipeline..."
    & $rs "scripts\20_measure_corpus.R" *>> "cache\measure_run.log"
    Start-Sleep -Seconds 2
}
Write-Host "DONE: $target written."
