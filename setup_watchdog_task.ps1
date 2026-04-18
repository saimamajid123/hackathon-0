# System Health Watchdog - Windows Task Scheduler Setup
# Run this script as Administrator

$ErrorActionPreference = "Stop"

# Configuration
$taskName = "SystemHealthWatchdog"
$taskPath = "\AI-Employee\$taskName"
$pythonPath = "python"
$scriptPath = "C:\hacathon0\watchdog.py"
$workDir = "C:\hacathon0"
$logPath = "C:\hacathon0\Vault\Logs"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "System Health Watchdog Setup" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "❌ Error: This script must be run as Administrator" -ForegroundColor Red
    Write-Host "Right-click PowerShell and select 'Run as Administrator'" -ForegroundColor Yellow
    exit 1
}

# Ensure log directory exists
if (-not (Test-Path $logPath)) {
    Write-Host "📁 Creating log directory: $logPath" -ForegroundColor Yellow
    New-Item -ItemType Directory -Path $logPath -Force | Out-Null
    Write-Host "✅ Log directory created" -ForegroundColor Green
} else {
    Write-Host "✅ Log directory exists" -ForegroundColor Green
}

# Check if watchdog.py exists
if (-not (Test-Path "$workDir\watchdog.py")) {
    Write-Host "❌ Error: watchdog.py not found at $workDir" -ForegroundColor Red
    exit 1
}
Write-Host "✅ watchdog.py found" -ForegroundColor Green

# Check if psutil is installed
Write-Host "🔍 Checking dependencies..." -ForegroundColor Yellow
try {
    python -c "import psutil" 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ psutil installed" -ForegroundColor Green
    } else {
        throw "psutil not installed"
    }
} catch {
    Write-Host "⚠️  psutil not detected. Installing..." -ForegroundColor Yellow
    python -m pip install psutil
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ psutil installed" -ForegroundColor Green
    } else {
        Write-Host "❌ Failed to install psutil. Install manually: python -m pip install psutil" -ForegroundColor Red
        exit 1
    }
}

# Check if filelock is installed
try {
    python -c "import filelock" 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ filelock installed" -ForegroundColor Green
    } else {
        throw "filelock not installed"
    }
} catch {
    Write-Host "⚠️  filelock not detected. Installing..." -ForegroundColor Yellow
    python -m pip install filelock
    if ($LASTEXITCODE -eq 0) {
        Write-Host "✅ filelock installed" -ForegroundColor Green
    } else {
        Write-Host "❌ Failed to install filelock. Install manually: python -m pip install filelock" -ForegroundColor Red
        exit 1
    }
}

Write-Host ""

# Delete existing task if it exists
$existingTask = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($existingTask) {
    Write-Host "🗑️  Removing existing task..." -ForegroundColor Yellow
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    Write-Host "✅ Existing task removed" -ForegroundColor Green
}

# Create trigger (runs every 5 minutes indefinitely)
Write-Host "⏰ Creating scheduled task trigger (every 5 minutes)..." -ForegroundColor Yellow
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Minutes 5)

# Create action
$action = New-ScheduledTaskAction -Execute $pythonPath -Argument "$scriptPath --once" -WorkingDirectory $workDir

# Create settings
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 2) `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1)

# Register task
Write-Host "📝 Registering scheduled task..." -ForegroundColor Yellow
Register-ScheduledTask `
    -TaskPath $taskPath `
    -TaskName $taskName `
    -Trigger $trigger `
    -Action $action `
    -Settings $settings `
    -Description "System Health Watchdog - Monitors processes every 5 minutes and restarts if stopped. Logs to Vault/Logs/system_health.md" `
    -Force | Out-Null

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "✅ Task Created Successfully!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Task Name:    $taskName" -ForegroundColor White
Write-Host "Task Path:    $taskPath" -ForegroundColor White
Write-Host "Schedule:     Every 5 minutes" -ForegroundColor White
Write-Host "Script:       $scriptPath" -ForegroundColor White
Write-Host "Log File:     $logPath\system_health.md" -ForegroundColor White
Write-Host ""
Write-Host "Useful Commands:" -ForegroundColor Yellow
Write-Host "---------------" -ForegroundColor Yellow
Write-Host "View status:          Get-ScheduledTask -TaskName '$taskName'" -ForegroundColor Gray
Write-Host "Run now:              Start-ScheduledTask -TaskName '$taskName'" -ForegroundColor Gray
Write-Host "View task history:    Get-WinEvent -LogName Microsoft-Windows-TaskScheduler/Operational | Where-Object {`$_.Message -like '*$taskName*'} | Select-Object -First 10" -ForegroundColor Gray
Write-Host "Disable task:         Disable-ScheduledTask -TaskName '$taskName'" -ForegroundColor Gray
Write-Host "Enable task:          Enable-ScheduledTask -TaskName '$taskName'" -ForegroundColor Gray
Write-Host "Delete task:          Unregister-ScheduledTask -TaskName '$taskName' -Confirm:`$false" -ForegroundColor Gray
Write-Host ""

# Ask user if they want to run the task now
$runNow = Read-Host "Run health check now? (y/n)"
if ($runNow -eq "y" -or $runNow -eq "Y") {
    Write-Host ""
    Write-Host "🚀 Running initial health check..." -ForegroundColor Yellow
    Start-ScheduledTask -TaskName $taskName
    Start-Sleep -Seconds 3
    
    # Show task status
    $taskStatus = Get-ScheduledTask -TaskName $taskName
    Write-Host "Task status: $($taskStatus.State)" -ForegroundColor Green
    
    # Show log file if it exists
    $logFile = Join-Path $logPath "system_health.md"
    if (Test-Path $logFile) {
        Write-Host ""
        Write-Host "📄 Latest health log:" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Cyan
        Get-Content $logFile | Select-Object -Last 20
        Write-Host "========================================" -ForegroundColor Cyan
    }
}

Write-Host ""
Write-Host "📖 For more information, see: WATCHDOG_SETUP.md" -ForegroundColor Cyan
Write-Host ""
