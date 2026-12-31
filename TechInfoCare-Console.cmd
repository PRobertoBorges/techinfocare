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

rem "-Action Check" (como primeiro argumento) e para tarefas e scripts: nao pausa e devolve o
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

rem Antes de abrir, confere a assinatura do script de entrada e se uma politica do Windows (Diretiva de Grupo, que
rem vale mais que o -ExecutionPolicy do processo) barra os scripts: Restricted, ou AllSigned com o script sem
rem assinatura valida. Com assinatura valida, o processo abre com AllSigned, sem Bypass e sem desbloquear arquivo
rem nenhum. Sem assinatura, Bypass so neste processo e so para o script proprio: sem ela, a politica padrao do
rem Windows barraria o proprio programa. Com -RequireSigned (ou TECHINFOCARE_REQUIRE_SIGNED=1), copia sem assinatura
rem valida nao roda. Nada aqui desbloqueia a pasta: o desbloqueio, quando acontece, e por arquivo instalado e so
rem depois de o manifesto conferir (modules\Install.psm1). A sonda e um -Command, que roda mesmo com a politica
rem fechada e nao precisa de Bypass; ela devolve 5 (politica barra), 6 (-RequireSigned sem assinatura), 10 (assinado)
rem ou 0 (sem assinatura). Os caminhos vao por variavel de ambiente, para funcionar com aspas simples na pasta.
set "TECHINFOCARE_ROOT=%~dp0"
set "TECHINFOCARE_SCRIPT=TechInfoCare.Console.ps1"
for %%A in (%*) do if /i "%%~A"=="-RequireSigned" set "TECHINFOCARE_REQUIRE_SIGNED=1"
"%TECHINFOCARE_PS%" -NoProfile -NonInteractive -Command "$r = $env:TECHINFOCARE_ROOT; $s = 'Unknown'; try { $s = [string](Get-AuthenticodeSignature -LiteralPath (Join-Path $r $env:TECHINFOCARE_SCRIPT)).Status } catch { }; $p = ''; foreach ($x in 'MachinePolicy', 'UserPolicy') { $p = [string](Get-ExecutionPolicy -Scope $x); if ($p -ne 'Undefined') { break } }; if ($p -eq 'Restricted' -or ($p -eq 'AllSigned' -and $s -ne 'Valid')) { exit 5 }; if ($env:TECHINFOCARE_REQUIRE_SIGNED -eq '1' -and $s -ne 'Valid') { exit 6 }; if ($s -eq 'Valid') { exit 10 }; exit 0" >nul 2>&1
set "TECHINFOCARE_PROBE=%ERRORLEVEL%"
if "%TECHINFOCARE_PROBE%"=="5" goto politica
if "%TECHINFOCARE_PROBE%"=="6" goto assinado
set "TECHINFOCARE_POLICY=Bypass"
if "%TECHINFOCARE_PROBE%"=="10" set "TECHINFOCARE_POLICY=AllSigned"

rem TECHINFOCARE_FROM_CMD: quem pausa no fim, quando algo da errado, e este arquivo (o script nao pausa de novo).
set "TECHINFOCARE_FROM_CMD=1"
"%TECHINFOCARE_PS%" -NoProfile -ExecutionPolicy %TECHINFOCARE_POLICY% -File "%~dp0TechInfoCare.Console.ps1" %*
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

:assinado
echo.
echo   O TechInfoCare foi aberto com -RequireSigned, mas esta copia nao tem
echo   assinatura digital valida. Ele nao vai rodar. Use a copia assinada ou
echo   abra sem -RequireSigned.
echo.
echo   TechInfoCare was opened with -RequireSigned, but this copy has no valid
echo   digital signature. It will not run. Use the signed copy or open it
echo   without -RequireSigned.
echo.
echo   TechInfoCare se abrio con -RequireSigned, pero esta copia no tiene una
echo   firma digital valida. No se ejecutara. Usa la copia firmada o abrelo
echo   sin -RequireSigned.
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
