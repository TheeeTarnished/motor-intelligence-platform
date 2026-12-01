[CmdletBinding()]
param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot "..\backups")
)

$ErrorActionPreference = "Stop"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$composeFile = Join-Path $repoRoot "docker-compose.yml"
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$OutputDirectory = (Resolve-Path $OutputDirectory).Path
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$backupName = "motor-intelligence-$timestamp.dump"
$backupFile = Join-Path $OutputDirectory $backupName
$containerPath = "/tmp/$backupName"

Write-Host "Creating PostgreSQL backup: $backupFile"
& docker compose -f $composeFile exec -T postgres pg_dump --format=custom --no-owner --no-acl -U motor_app -d motor_intelligence_db --file=$containerPath
if ($LASTEXITCODE -ne 0) { throw "Database backup failed. Check that Docker and the PostgreSQL service are running." }
try {
    & docker compose -f $composeFile cp "postgres:$containerPath" $backupFile
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $backupFile) -or (Get-Item $backupFile).Length -eq 0) {
        Remove-Item $backupFile -ErrorAction SilentlyContinue
        throw "Could not copy a valid database backup to the host."
    }
}
finally {
    & docker compose -f $composeFile exec -T postgres rm -f $containerPath | Out-Null
}

Write-Host "Backup complete: $((Get-Item $backupFile).Length) bytes"
