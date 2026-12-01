[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = "High")]
param(
    [Parameter(Mandatory = $true)]
    [ValidateScript({ Test-Path $_ -PathType Leaf })]
    [string]$BackupFile
)

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$composeFile = Join-Path $repoRoot "docker-compose.yml"
$BackupFile = (Resolve-Path $BackupFile).Path

if (-not $PSCmdlet.ShouldProcess("database motor_intelligence_db", "Restore from $BackupFile (overwrites existing data)")) {
    return
}

Write-Warning "Restore will overwrite existing objects in the target database. A current backup is strongly recommended."
$containerPath = "/tmp/motor-intelligence-restore.dump"
& docker compose -f $composeFile cp $BackupFile "postgres:$containerPath"
if ($LASTEXITCODE -ne 0) { throw "Could not copy backup into the PostgreSQL container." }
try {
    & docker compose -f $composeFile exec -T postgres pg_restore --single-transaction --clean --if-exists --no-owner --no-acl -U motor_app -d motor_intelligence_db $containerPath
    if ($LASTEXITCODE -ne 0) { throw "Database restore failed. The single-transaction restore was rolled back; validate the database before retrying." }
}
finally {
    & docker compose -f $composeFile exec -T postgres rm -f $containerPath | Out-Null
}
Write-Host "Restore complete. Validate the database before returning the application to service."
