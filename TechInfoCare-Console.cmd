@echo off
rem TechInfoCare - menu de texto no terminal. Aceita os parametros do script, por exemplo:
rem   TechInfoCare-Console.cmd -Action Report -ReportDirectory "D:\Relatorios"
setlocal
rem A pasta de onde o comando foi digitado: um -ReportDirectory relativo vale a partir dela.
set "TECHINFOCARE_CALLER_DIR=%CD%"
rem A pagina de codigo do terminal volta a de antes no fim: o chcp e o PowerShell a trocam para UTF-8, e a troca
rem ficaria no terminal de quem digitou o comando. O numero e o ultimo item da linha do chcp; o ~n tira o ponto que
rem alguns idiomas poem depois dele ("850.").
set "TECHINFOCARE_CP="
for /f "tokens=*" %%a in ('%SystemRoot%\System32\chcp.com') do for %%b in (%%a) do set "TECHINFOCARE_CP=%%~nb"
"%SystemRoot%\System32\chcp.com" 65001 >nul
rem Numa pasta de rede (\\servidor\pasta) o cmd nao entra e reclamaria; os caminhos daqui em diante sao completos.
cd /d "%~dp0" 2>nul

rem "-Action Check" (como primeiro argumento) e para tarefas e scripts: nao desbloqueia arquivos, nao pausa e devolve o
rem codigo de saida da verificacao (0 em dia, 1 atencao, 2 critico, 3 nao foi possivel avaliar). O que impede a
rem verificacao de rodar (um arquivo que falta, o PowerShell ausente ou barrado por uma politica) tambem sai com o 3.
set "TECHINFOCARE_QUIET="
if /i "%~1"=="-Action" if /i "%~2"=="Check" set "TECHINFOCARE_QUIET=1"
if /i "%~1"=="-Action:Check" set "TECHINFOCARE_QUIET=1"

rem Aberto de dentro do zip (o Explorador extrai so este arquivo) ou com a pasta extraida pela metade: avisa e para.
if not exist "%~dp0TechInfoCare.Console.ps1" goto faltam
if not exist "%~dp0modules\Modules.psd1" goto faltam

rem O Windows PowerShell 5.1 de 64 bits, pelo caminho completo (e nao o primeiro do PATH): aberto por um programa de 32
rem bits, o System32 seria trocado pelo SysWOW64 e o PowerShell de 32 bits leria outra parte do registro (inicializacao
rem e ajustes errados). O Sysnative so existe para processos de 32 bits e leva ao System32 de verdade.
set "TECHINFOCARE_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "TECHINFOCARE_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%TECHINFOCARE_PS%" goto sempowershell
rem Os modulos do PowerShell, so os do Windows: nem os da pasta Documentos da conta (qualquer programa dela grava ali),
rem nem os do PowerShell 7, que passa adiante o caminho dele a quem abre e deixa o 5.1 sem os seus.
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules"

rem Antes de abrir, tira a marca de "baixado da internet" dos arquivos extraidos (evita avisos de seguranca; com
rem -Action Check, nao mexe em nada) e confere se uma politica do Windows (Diretiva de Grupo, que vale mais que o
rem -ExecutionPolicy Bypass) barra os scripts: Restricted, ou AllSigned com o script sem assinatura valida. Sem isto, o
rem erro do PowerShell sairia em ingles e a verificacao, com o 1 (atencao). Um comando (-Command) roda mesmo com a
rem politica fechada; o 5 quer dizer que ela barra. Os caminhos vao por variavel de ambiente, para funcionar com aspas
rem simples no nome da pasta.
set "TECHINFOCARE_ROOT=%~dp0"
set "TECHINFOCARE_SCRIPT=TechInfoCare.Console.ps1"
set "TECHINFOCARE_UNBLOCK=1"
if defined TECHINFOCARE_QUIET set "TECHINFOCARE_UNBLOCK="
"%TECHINFOCARE_PS%" -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command "$r = $env:TECHINFOCARE_ROOT; if ($env:TECHINFOCARE_UNBLOCK) { Get-ChildItem -LiteralPath $r -Recurse -File -ErrorAction SilentlyContinue | Unblock-File -ErrorAction SilentlyContinue }; $p = ''; foreach ($s in 'MachinePolicy', 'UserPolicy') { $p = [string](Get-ExecutionPolicy -Scope $s); if ($p -ne 'Undefined') { break } }; if ($p -eq 'Restricted' -or ($p -eq 'AllSigned' -and (Get-AuthenticodeSignature -LiteralPath (Join-Path $r $env:TECHINFOCARE_SCRIPT)).Status -ne 'Valid')) { exit 5 }; exit 0" >nul 2>&1
if "%ERRORLEVEL%"=="5" goto politica

rem TECHINFOCARE_FROM_CMD: quem pausa no fim, quando algo da errado, e este arquivo (o script nao pausa de novo).
set "TECHINFOCARE_FROM_CMD=1"
"%TECHINFOCARE_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0TechInfoCare.Console.ps1" %*
set "TECHINFOCARE_CODE=%ERRORLEVEL%"

if defined TECHINFOCARE_QUIET goto sair

if not "%TECHINFOCARE_CODE%"=="0" (
    echo.
    echo   O TechInfoCare terminou com o codigo %TECHINFOCARE_CODE%: a mensagem acima diz o motivo.
    echo   TechInfoCare ended with code %TECHINFOCARE_CODE%: the message above says why.
    echo   TechInfoCare termino con el codigo %TECHINFOCARE_CODE%: el mensaje de arriba dice el motivo.
    pause
)
goto sair

:faltam
rem Ainda sem o PowerShell, o aviso sai nos tres idiomas do TechInfoCare.
echo.
echo   Faltam arquivos do TechInfoCare nesta pasta.
echo   Abra o TechInfoCare.zip, clique em "Extrair tudo" e depois abra
echo   o TechInfoCare-Console.cmd que estiver na pasta nova.
echo.
echo   Some TechInfoCare files are missing from this folder.
echo   Open TechInfoCare.zip, click "Extract all" and then open
echo   TechInfoCare-Console.cmd from the new folder.
echo.
echo   Faltan archivos de TechInfoCare en esta carpeta.
echo   Abre TechInfoCare.zip, haz clic en "Extraer todo" y luego abre
echo   TechInfoCare-Console.cmd en la carpeta nueva.
echo.
goto falhou

:sempowershell
echo.
echo   O TechInfoCare precisa do Windows PowerShell 5.1, e ele nao esta neste Windows:
echo   %TECHINFOCARE_PS%
echo.
echo   TechInfoCare needs Windows PowerShell 5.1, and it is not on this Windows.
echo.
echo   TechInfoCare necesita Windows PowerShell 5.1, y no esta en este Windows.
echo.
goto falhou

:politica
echo.
echo   Uma politica do Windows (Diretiva de Grupo) bloqueia os scripts do
echo   PowerShell neste PC, e o TechInfoCare e feito deles. Quem administra o PC
echo   pode liberar na politica de execucao do PowerShell (ExecutionPolicy).
echo.
echo   A Windows policy (Group Policy) blocks PowerShell scripts on this PC,
echo   and TechInfoCare is made of them. Whoever manages this PC can allow them
echo   in the PowerShell execution policy (ExecutionPolicy).
echo.
echo   Una directiva de Windows (Directiva de grupo) bloquea los scripts de
echo   PowerShell en este PC, y TechInfoCare esta hecho de ellos. Quien administra
echo   el PC puede permitirlos en la directiva de ejecucion (ExecutionPolicy).
echo.
goto falhou

:falhou
rem Numa tarefa ou script (-Action Check), sem pausa: o codigo 3 e "nao foi possivel avaliar".
set "TECHINFOCARE_CODE=1"
if defined TECHINFOCARE_QUIET set "TECHINFOCARE_CODE=3"
if not defined TECHINFOCARE_QUIET pause

:sair
if defined TECHINFOCARE_CP "%SystemRoot%\System32\chcp.com" %TECHINFOCARE_CP% >nul 2>&1
rem "endlocal & exit" na mesma linha: o valor e lido antes de a variavel ser descartada.
endlocal & exit /b %TECHINFOCARE_CODE%
