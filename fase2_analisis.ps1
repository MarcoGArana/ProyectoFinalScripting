# Fase 2 — Procesamiento y Análisis (PowerShell)
# Lee fase1_datos.csv, evalúa umbrales, genera reporte JSON

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$CsvFile = Join-Path $ScriptDir "fase1_datos.csv"
$JsonFile = Join-Path $ScriptDir "fase2_reporte.json"

# --- UMBRALES ---
$Thresholds = @{
    cpu    = @{ warning = 70; critical = 90 }
    ram    = @{ warning = 80; critical = 95 }
    disk   = @{ warning = 80; critical = 90 }
    log_critical = @{ warning = 1; critical = 10 }
}

# --- FUNCIONES ---
function Get-Status {
    param([double]$Value, [hashtable]$Threshold)
    if ($Value -ge $Threshold.critical) { return "CRITICAL" }
    elseif ($Value -ge $Threshold.warning) { return "WARNING" }
    else { return "NORMAL" }
}

# --- LECTURA CSV ---
if (-not (Test-Path $CsvFile)) {
    Write-Error "No se encontró $CsvFile"
    exit 1
}

$raw = Import-Csv -Path $CsvFile

# --- LIMPIEZA Y NORMALIZACIÓN ---
$data = @{}
foreach ($row in $raw) {
    $metric = $row.metric
    $value = $row.value -replace '[^0-9.\-]', ''
    $unit = $row.unit

    $data[$metric] = @{
        value  = [double]$value
        unit   = $unit
        raw    = $row.value
    }
}

# --- EVALUACIÓN DE UMBRALES ---
$timestamp = $raw[0].timestamp

# CPU
$cpuValue = if ($data.ContainsKey('cpu_usage')) { $data['cpu_usage'].value } else { 0 }
$cpuStatus = Get-Status -Value $cpuValue -Threshold $Thresholds.cpu

# RAM
$ramTotal = if ($data.ContainsKey('ram_total')) { $data['ram_total'].value } else { 1 }
$ramUsed = if ($data.ContainsKey('ram_used')) { $data['ram_used'].value } else { 0 }
$ramPercent = [math]::Round(($ramUsed / $ramTotal) * 100, 1)
$ramStatus = Get-Status -Value $ramPercent -Threshold $Thresholds.ram

# Disco
$diskPercent = if ($data.ContainsKey('disk_use_percent')) {
    [double]($data['disk_use_percent'].value)
} else { 0 }
$diskStatus = Get-Status -Value $diskPercent -Threshold $Thresholds.disk

# Logs
$logCritical = if ($data.ContainsKey('log_critical')) { $data['log_critical'].value } else { 0 }
$logWarning = if ($data.ContainsKey('log_warning')) { $data['log_warning'].value } else { 0 }
$logInfo = if ($data.ContainsKey('log_info')) { $data['log_info'].value } else { 0 }
$logTotal = if ($data.ContainsKey('log_total')) { $data['log_total'].value } else { 0 }
$logStatus = Get-Status -Value $logCritical -Threshold $Thresholds.log_critical

# --- STATUS GENERAL ---
$statuses = @($cpuStatus, $ramStatus, $diskStatus, $logStatus)
if ($statuses -contains "CRITICAL") {
    $overallStatus = "CRITICAL"
} elseif ($statuses -contains "WARNING") {
    $overallStatus = "WARNING"
} else {
    $overallStatus = "NORMAL"
}

# --- GENERAR REPORTE JSON ---
$report = @{
    timestamp = $timestamp
    overall_status = $overallStatus
    metrics = @{
        cpu = @{
            value = $cpuValue
            unit = "percent"
            status = $cpuStatus
        }
        ram = @{
            total = $data['ram_total'].value
            used = $data['ram_used'].value
            available = $data['ram_available'].value
            used_percent = $ramPercent
            unit = "MiB"
            status = $ramStatus
        }
        disk = @{
            size = $data['disk_size'].raw
            used = $data['disk_used'].raw
            available = $data['disk_available'].raw
            used_percent = $diskPercent
            status = $diskStatus
        }
        logs = @{
            total = $logTotal
            info = $logInfo
            warning = $logWarning
            critical = $logCritical
            status = $logStatus
        }
    }
    thresholds = $Thresholds
}

$report | ConvertTo-Json -Depth 5 | Set-Content -Path $JsonFile -Encoding UTF8

Write-Host "Análisis completado:"
Write-Host "  Status general: $overallStatus"
Write-Host "  CPU:    $cpuValue% [$cpuStatus]"
Write-Host "  RAM:    $ramPercent% [$ramStatus]"
Write-Host "  Disco:  $diskPercent% [$diskStatus]"
Write-Host "  Logs:   $logTotal eventos (CRITICAL: $logCritical) [$logStatus]"
Write-Host "  Reporte: $JsonFile"
