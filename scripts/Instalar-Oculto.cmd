@echo off
rem Chamado pelo instalador (.exe), sem janela: roda o Instalar.ps1 em modo silencioso e garante que
rem logs\resultado.txt exista no fim, mesmo que o PowerShell morra antes de escreve-lo.
rem Uso: Instalar-Oculto.cmd "<pasta de instalacao>" [OK|ERRO|ACEL]   (o 2o argumento so serve para simular)
rem Este arquivo deve ficar em ASCII puro, sem acentos e sem BOM.
set "RAIZ=%~1"
set "SIM=%~2"
set "SIMARG="
if defined SIM set "SIMARG=-Simular %SIM%"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Instalar.ps1" -Pasta "%RAIZ%" -AceitouLicencas -Silencioso %SIMARG%
if not exist "%RAIZ%\logs\resultado.txt" (
  if not exist "%RAIZ%\logs" mkdir "%RAIZ%\logs"
  > "%RAIZ%\logs\resultado.txt" echo ERRO
  >> "%RAIZ%\logs\resultado.txt" echo O instalador terminou de forma inesperada. Veja os registros na pasta logs.
)
