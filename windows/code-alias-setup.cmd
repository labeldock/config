@echo off
rem Link code-alias.ps1 (Claude Code aliases + pswin/pstab) into PowerShell profiles. See code-alias-setup.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0code-alias-setup.ps1" %*
