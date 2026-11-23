# Crea (o reinicia) las 3 bases de datos de la UTA en SQL Server local
# usando autenticación de Windows. Uso:  .\database\crear-bases.ps1
param([string]$Servidor = "localhost")

$ErrorActionPreference = "Stop"
$scripts = "01_academico.sql", "02_campus.sql", "03_comunicacion.sql"

foreach ($s in $scripts) {
    Write-Host "Ejecutando $s ..." -ForegroundColor Cyan
    # -E: autenticación de Windows | -C: confiar en el certificado local | -b: detenerse si hay error | -f 65001: UTF-8
    sqlcmd -S $Servidor -E -C -b -f 65001 -i (Join-Path $PSScriptRoot $s)
    if ($LASTEXITCODE -ne 0) { throw "Error ejecutando $s" }
}
Write-Host "Bases de datos listas." -ForegroundColor Green
