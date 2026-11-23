# Compila (si hace falta) e inicia todos los microservicios de la UTA.
# Uso:
#   .\iniciar-backend.ps1            -> abre una ventana por servicio (para ver sus registros)
#   .\iniciar-backend.ps1 -Oculto    -> los inicia en segundo plano, registros en backend\logs
#   .\iniciar-backend.ps1 -Compilar  -> fuerza recompilar antes de iniciar
param([switch]$Oculto, [switch]$Compilar)

$ErrorActionPreference = "Stop"
$backend = Join-Path $PSScriptRoot "backend"
$lib = Join-Path $backend "lib"

if ($Compilar -or -not (Test-Path (Join-Path $backend "api-gateway\target\api-gateway-1.0.0.jar"))) {
    Write-Host "Compilando backend con Maven..." -ForegroundColor Cyan
    Push-Location $backend
    mvn -q -B package -DskipTests
    $ok = $LASTEXITCODE -eq 0
    Pop-Location
    if (-not $ok) { throw "La compilación falló." }
}

# Orden de arranque: primero el registro (Eureka), luego los servicios y al final el gateway
$servicios = @(
    @{ Nombre = "discovery-server";     Puerto = 8761 },
    @{ Nombre = "academic-service";     Puerto = 8081 },
    @{ Nombre = "campus-service";       Puerto = 8082 },
    @{ Nombre = "announcement-service"; Puerto = 8083 },
    @{ Nombre = "ai-service";           Puerto = 8084 },
    @{ Nombre = "api-gateway";          Puerto = 8080 }
)

$logs = Join-Path $backend "logs"
New-Item -ItemType Directory -Force $logs | Out-Null

function Wait-Puerto([int]$puerto, [int]$segundos = 90) {
    $limite = (Get-Date).AddSeconds($segundos)
    while ((Get-Date) -lt $limite) {
        try { $c = New-Object Net.Sockets.TcpClient; $c.Connect("localhost", $puerto); $c.Close(); return $true } catch { Start-Sleep -Milliseconds 700 }
    }
    return $false
}

foreach ($s in $servicios) {
    $jar = Join-Path $backend "$($s.Nombre)\target\$($s.Nombre)-1.0.0.jar"
    $args = @("-Djava.library.path=$lib", "-Dfile.encoding=UTF-8", "-jar", "`"$jar`"")
    Write-Host ("Iniciando {0,-22} (puerto {1})..." -f $s.Nombre, $s.Puerto) -NoNewline
    if ($Oculto) {
        Start-Process java -ArgumentList $args -WindowStyle Hidden `
            -RedirectStandardOutput (Join-Path $logs "$($s.Nombre).log") `
            -RedirectStandardError (Join-Path $logs "$($s.Nombre).err.log")
    } else {
        Start-Process powershell -ArgumentList "-NoExit", "-Command", "`$Host.UI.RawUI.WindowTitle='$($s.Nombre)'; java $($args -join ' ')"
    }
    if (Wait-Puerto $s.Puerto) { Write-Host " OK" -ForegroundColor Green } else { Write-Host " no respondió a tiempo" -ForegroundColor Yellow }
}

Write-Host "`nEsperando a que los servicios se registren en Eureka..." -ForegroundColor Cyan
Start-Sleep -Seconds 12
Write-Host "Backend listo:  API Gateway http://localhost:8080  |  Eureka http://localhost:8761" -ForegroundColor Green
