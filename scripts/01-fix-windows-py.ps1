<#
.SYNOPSIS
    Fixes the GOAD `WindowsCommand.is_in_path()` bug on Windows hosts.
    GOAD-Light / GOAD ana branch'inde Windows'a özel bug'ı düzeltir.

.DESCRIPTION
    On current GOAD `main`, `goad.py` crashes on Windows before the console
    even opens:
        TypeError: WindowsCommand.is_in_path() takes 2 positional arguments
        but 3 were given
    Because `on_ludus()` calls `is_in_path('ludus', False)` but the Windows
    override lacks the `show_log` parameter. This script adds it.

.USAGE
    Run from the GOAD repo root (the folder containing goad.py):
        powershell -ExecutionPolicy Bypass -File scripts\01-fix-windows-py.ps1
#>

$ErrorActionPreference = "Stop"
$file = Join-Path (Get-Location) "goad\command\windows.py"

if (-not (Test-Path $file)) {
    Write-Host "[!] goad\command\windows.py bulunamadi. Bu scripti GOAD repo kokunde calistir." -ForegroundColor Red
    Write-Host "    (goad.py ile ayni klasorde olmalisin)" -ForegroundColor Red
    exit 1
}

$content = Get-Content $file -Raw

$old = @"
    def is_in_path(self, bin_file):
        command = f'where {bin_file} >nul'
        try:
            subprocess.run(command, shell=True, check=True)
            Log.success(f'{bin_file} found in PATH')
            return True
        except subprocess.CalledProcessError as e:
            Log.error(f'{bin_file} not found in PATH')
            return False
"@

$new = @"
    def is_in_path(self, bin_file, show_log=True):
        command = f'where {bin_file} >nul'
        try:
            subprocess.run(command, shell=True, check=True)
            if show_log:
                Log.success(f'{bin_file} found in PATH')
            return True
        except subprocess.CalledProcessError as e:
            if show_log:
                Log.error(f'{bin_file} not found in PATH')
            return False
"@

if ($content -match "def is_in_path\(self, bin_file, show_log=True\)") {
    Write-Host "[=] Yama zaten uygulanmis, bir sey yapilmadi." -ForegroundColor Yellow
    exit 0
}

if ($content.Contains($old.Trim())) {
    # Normalize line endings for a reliable replace
    $content = $content -replace [regex]::Escape("def is_in_path(self, bin_file):"), "def is_in_path(self, bin_file, show_log=True):"
    $content = $content -replace [regex]::Escape("            Log.success(f'{bin_file} found in PATH')"), "            if show_log:`n                Log.success(f'{bin_file} found in PATH')"
    $content = $content -replace [regex]::Escape("            Log.error(f'{bin_file} not found in PATH')"), "            if show_log:`n                Log.error(f'{bin_file} not found in PATH')"
    Set-Content -Path $file -Value $content -NoNewline -Encoding UTF8
    Write-Host "[+] YAMA OK - windows.py duzeltildi." -ForegroundColor Green
} else {
    # Fallback: at least fix the signature (resolves the crash)
    $content = $content -replace [regex]::Escape("def is_in_path(self, bin_file):"), "def is_in_path(self, bin_file, show_log=True):"
    Set-Content -Path $file -Value $content -NoNewline -Encoding UTF8
    Write-Host "[+] Imza duzeltildi (crash cozuldu). Baslangicta zararsiz 'ludus not found' satirlari gorebilirsin." -ForegroundColor Green
}
