# Detiene todos los microservicios de la UTA (procesos java que ejecutan los .jar del proyecto).
Get-CimInstance Win32_Process -Filter "Name = 'java.exe'" |
    Where-Object { $_.CommandLine -match '(discovery-server|academic-service|campus-service|announcement-service|ai-service|api-gateway)-1\.0\.0\.jar' } |
    ForEach-Object {
        Write-Host "Deteniendo PID $($_.ProcessId)"
        Stop-Process -Id $_.ProcessId -Force
    }
Write-Host "Servicios detenidos." -ForegroundColor Green
