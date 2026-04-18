# CEO Weekly Briefing - Windows Task Scheduler Setup
# Run this script as Administrator

$ErrorActionPreference = "Stop"

# Configuration
$taskName = "CEOWeeklyBriefing"
$taskPath = "\AI-Employee\$taskName"
$pythonPath = "python"
$scriptPath = "C:\hacathon0\weekly_ceo_briefing.py"
$workDir = "C:\hacathon0"
$logPath = "C:\hacathon0\Logs"
$briefingsPath = "C:\hacathon0\Vault\Briefings"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "CEO Weekly Briefing Setup" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# Check if running as administrator
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Host "❌ Error: This script must be run as Administrator" -ForegroundColor Red
    Write-Host "Right-click PowerShell and select 'Run as Administrator'" -ForegroundColor Yellow
    exit 1
}

# Ensure directories exist
foreach ($dir in @($logPath, $briefingsPath)) {
    if (-not (Test-Path $dir)) {
        Write-Host "📁 Creating directory: $dir" -ForegroundColor Yellow
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Write-Host "✅ Directory created" -ForegroundColor Green
    } else {
        Write-Host "✅ Directory exists: $dir" -ForegroundColor Green
    }
}

# Check if weekly_ceo_briefing.py exists
if (-not (Test-Path "$workDir\weekly_ceo_briefing.py")) {
    Write-Host "❌ Error: weekly_ceo_briefing.py not found at $workDir" -ForegroundColor Red
    exit 1
}
Write-Host "✅ weekly_ceo_briefing.py found" -ForegroundColor Green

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

# Create trigger: Every Sunday at 9:00 AM
# Sunday = day of week 0 in cron, but in Windows we use -DayOfWeek Sunday
Write-Host "⏰ Creating scheduled task trigger (Every Sunday at 9:00 AM)..." -ForegroundColor Yellow
$trigger = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Sunday -At 9:00

# Create action
$action = New-ScheduledTaskAction -Execute $pythonPath -Argument "$scriptPath --once" -WorkingDirectory $workDir

# Create settings
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 10) `
    -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 5)

# Register task
Write-Host "📝 Registering scheduled task..." -ForegroundColor Yellow
Register-ScheduledTask `
    -TaskPath $taskPath `
    -TaskName $taskName `
    -Trigger $trigger `
    -Action $action `
    -Settings $settings `
    -Description "CEO Weekly Briefing - Generates executive briefing every Sunday at 9 AM. Output: Vault/Briefings/YYYY-MM-DD_CEO_Briefing.md" `
    -Force | Out-Null

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "✅ Task Created Successfully!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Task Name:    $taskName" -ForegroundColor White
Write-Host "Task Path:    $taskPath" -ForegroundColor White
Write-Host "Schedule:     Every Sunday at 9:00 AM" -ForegroundColor White
Write-Host "Script:       $scriptPath" -ForegroundColor White
Write-Host "Output:       $briefingsPath\YYYY-MM-DD_CEO_Briefing.md" -ForegroundColor White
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
$runNow = Read-Host "Generate briefing now? (y/n)"
if ($runNow -eq "y" -or $runNow -eq "Y") {
    Write-Host ""
    Write-Host "📊 Generating CEO Briefing..." -ForegroundColor Yellow
    Start-ScheduledTask -TaskName $taskName
    Start-Sleep -Seconds 5
    
    # Show task status
    $taskStatus = Get-ScheduledTask -TaskName $taskName
    Write-Host "Task status: $($taskStatus.State)" -ForegroundColor Green
    
    # Show briefing file if it exists
    $briefingFiles = Get-ChildItem -Path $briefingsPath -Filter "*_CEO_Briefing.md" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($briefingFiles) {
        Write-Host ""
        Write-Host "📄 Latest CEO Briefing:" -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Cyan
        Get-Content $briefingFiles.FullName | Select-Object -First 30
        Write-Host "========================================" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Full briefing: $($briefingFiles.FullName)" -ForegroundColor Cyan
    }
}

Write-Host ""
Write-Host "📖 For more information, see: CEO_BRIEFING_CRON.md" -ForegroundColor Cyan
Write-Host ""
