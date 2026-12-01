[CmdletBinding()]
param(
    [switch]$SkipDockerBuild
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$envFile = Join-Path $repoRoot '.env.mip.local'

function New-RandomHex([int]$Bytes = 32) {
    $buffer = New-Object byte[] $Bytes
    $generator = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try { $generator.GetBytes($buffer) } finally { $generator.Dispose() }
    return ([System.BitConverter]::ToString($buffer).Replace('-', '').ToLowerInvariant())
}

if (-not (Test-Path $envFile)) {
    $dbPassword = New-RandomHex 24
    $content = @"
POSTGRES_DB=motor_intelligence_db
POSTGRES_USER=motor_app
POSTGRES_PASSWORD=$dbPassword
DATABASE_URL=postgresql://motor_app:$dbPassword@localhost:5434/motor_intelligence_db?schema=public
DATABASE_URL_DOCKER=postgresql://motor_app:$dbPassword@postgres:5432/motor_intelligence_db?schema=public
AUTH_ACCESS_TOKEN_SECRET=$(New-RandomHex 48)
AUTH_REFRESH_TOKEN_SECRET=$(New-RandomHex 48)
JWT_ACCESS_SECRET=$(New-RandomHex 48)
JWT_REFRESH_SECRET=$(New-RandomHex 48)
LLM_PROVIDER=
LLM_API_KEY=
LLM_MODEL=
LLM_TIMEOUT_MS=10000
NODE_ENV=development
WEB_AUTH_URL=http://localhost:3000
"@
    Set-Content -Path $envFile -Value $content -Encoding utf8
    Write-Host 'Created .env.mip.local with local-only random credentials. Values are not printed.'
} else {
    Write-Host 'Using existing .env.mip.local; it will not be overwritten.'
}

$variables = @{}
Get-Content $envFile | ForEach-Object {
    if ($_ -match '^\s*([^#=]+)=(.*)$') {
        $variables[$matches[1].Trim()] = $matches[2].Trim().Trim('"')
    }
}
foreach ($required in @('POSTGRES_PASSWORD', 'DATABASE_URL', 'DATABASE_URL_DOCKER', 'AUTH_ACCESS_TOKEN_SECRET', 'AUTH_REFRESH_TOKEN_SECRET')) {
    if (-not $variables.ContainsKey($required) -or [string]::IsNullOrWhiteSpace($variables[$required]) -or $variables[$required] -match '^replace-') {
        throw "Set a valid $required value in .env.mip.local. Secrets are kept local and are never displayed by this script."
    }
}

Push-Location $repoRoot
try {
    npm install
    if ($LASTEXITCODE -ne 0) { throw 'npm install failed.' }

    docker compose --env-file $envFile up -d postgres
    if ($LASTEXITCODE -ne 0) { throw 'Could not start local PostgreSQL. Check Docker Desktop.' }

    $env:DATABASE_URL = $variables['DATABASE_URL']
    npm run prisma:generate
    if ($LASTEXITCODE -ne 0) { throw 'Prisma client generation failed.' }
    npm run prisma:migrate
    if ($LASTEXITCODE -ne 0) { throw 'Prisma migration failed.' }
    npm run prisma:seed
    if ($LASTEXITCODE -ne 0) { throw 'Component catalog seed failed.' }

    if (-not $SkipDockerBuild) {
        docker compose --env-file $envFile up -d --build api web-auth
        if ($LASTEXITCODE -ne 0) { throw 'Could not build/start API and authentication web.' }
    }

    Write-Host 'Local services are ready. API: http://localhost:3001/api/v1/health; web auth: http://localhost:3000.'
    Write-Host 'Run Flutter separately from mobile_app: flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3001/api/v1'
} finally {
    Remove-Item Env:DATABASE_URL -ErrorAction SilentlyContinue
    Pop-Location
}
