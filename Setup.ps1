# Windows Setup Script for TUNNELD VPN
# Run this in PowerShell as Administrator

param(
    [ValidateSet('build', 'run', 'clean', 'check')]
    [string]$Action = 'build'
)

$PROJECT_PATH = "c:\Users\TAENTED\Desktop\taented_vpn"
$WINTUN_PATH = "C:\Program Files\Cloudflare\Cloudflare WARP\wintun.dll"

function Test-Administrator {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Check-Prerequisites {
    Write-Host " Checking prerequisites..." -ForegroundColor Cyan
    
    # Check admin
    if (!(Test-Administrator)) {
        Write-Host " Must run as Administrator!" -ForegroundColor Red
        Write-Host "   Right-click PowerShell → 'Run as administrator'" -ForegroundColor Yellow
        exit 1
    }
    Write-Host "✓ Running as Administrator" -ForegroundColor Green
    
    # Check Rust
    $rustVersion = rustc --version 2>$null
    if ($null -eq $rustVersion) {
        Write-Host " Rust not installed!" -ForegroundColor Red
        Write-Host "   Install from: https://rustup.rs/" -ForegroundColor Yellow
        exit 1
    }
    Write-Host "✓ Rust installed: $rustVersion" -ForegroundColor Green
    
    # Check Wintun
    if (!(Test-Path $WINTUN_PATH)) {
        Write-Host " WARNING: Wintun DLL not found at $WINTUN_PATH" -ForegroundColor Yellow
        Write-Host "   Install Cloudflare WARP or check path in src/main.rs" -ForegroundColor Yellow
    } else {
        Write-Host "✓ Wintun DLL found" -ForegroundColor Green
    }
    
    # Check Cargo
    $cargoVersion = cargo --version 2>$null
    if ($null -eq $cargoVersion) {
        Write-Host " Cargo not installed!" -ForegroundColor Red
        exit 1
    }
    Write-Host " Cargo installed: $cargoVersion" -ForegroundColor Green
}

function Build-VPN {
    Write-Host "`n Building TUNNELD VPN..." -ForegroundColor Cyan
    cd $PROJECT_PATH
    cargo build --release --features wintun 2>&1
    
    if ($LASTEXITCODE -ne 0) {
        Write-Host " Build failed!" -ForegroundColor Red
        exit 1
    }
    
    Write-Host " Build successful!" -ForegroundColor Green
    Write-Host "`nExecutable: $PROJECT_PATH\target\release\tunneld.exe" -ForegroundColor Yellow
}

function Run-VPN {
    Write-Host "`n Running TUNNELD VPN..." -ForegroundColor Cyan
    
    $exePath = "$PROJECT_PATH\target\release\tunneld.exe"
    if (!(Test-Path $exePath)) {
        Write-Host " Executable not found. Run 'Setup.ps1 build' first" -ForegroundColor Red
        exit 1
    }
    
    Write-Host "`nAvailable states: us-al, us-ca, us-tx, us-ny, us-fl" -ForegroundColor Yellow
    
    # Try to get state from environment or prompt
    $state = $env:VPN_STATE
    if ([string]::IsNullOrEmpty($state)) {
        $state = Read-Host "Enter VPN state (e.g., us-ca)"
    }
    
    $env:VPN_STATE = $state
    & $exePath
}

function Clean-Build {
    Write-Host "`n Cleaning build artifacts..." -ForegroundColor Cyan
    cd $PROJECT_PATH
    cargo clean 2>&1
    Write-Host " Clean complete" -ForegroundColor Green
}

function Check-Status {
    Write-Host "`n Checking status..." -ForegroundColor Cyan
    
    # Check adapter
    $adapter = Get-NetAdapter -Name "tunneld" -ErrorAction SilentlyContinue
    if ($adapter) {
        Write-Host " Adapter found: $($adapter.Name)" -ForegroundColor Green
        Write-Host "  Status: $($adapter.Status)"
        Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "tunneld" -ErrorAction SilentlyContinue |
            ForEach-Object { Write-Host "  IP: $($_.IPAddress)" }
    } else {
        Write-Host " Adapter not found (will be created on next run)" -ForegroundColor Yellow
    }
    
    # Check routes
    $route = Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue
    if ($route) {
        Write-Host " Default route configured"
    } else {
        Write-Host " No default route found"
    }
}

# Main
Clear-Host
Write-Host "════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  TUNNELD VPN - Windows Setup & Control Script" -ForegroundColor Cyan
Write-Host "════════════════════════════════════════════════════" -ForegroundColor Cyan

Check-Prerequisites

switch ($Action.ToLower()) {
    'build' { Build-VPN }
    'run' { 
        if (!(Test-Path "$PROJECT_PATH\target\release\tunneld.exe")) {
            Build-VPN
        }
        Run-VPN
    }
    'clean' { Clean-Build }
    'check' { Check-Status }
    default { Write-Host "Usage: .\Setup.ps1 [build|run|clean|check]" }
}

Write-Host "`n════════════════════════════════════════════════════" -ForegroundColor Cyan
