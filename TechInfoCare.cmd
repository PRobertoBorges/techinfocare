@echo off
rem TechInfoCare - abre a janela (interface grafica). Para o menu de texto, use TechInfoCare-Console.cmd.
setlocal
rem Numa pasta de rede (\\servidor\pasta) o cmd nao entra e reclamaria; os caminhos daqui em diante sao completos.
cd /d "%~dp0" 2>nul

rem Aberto de dentro do zip (o Explorador extrai so este arquivo), com a pasta extraida pela metade ou com um arquivo
rem posto em quarentena pelo antivirus, o PowerShell abriria escondido e nada apareceria: avisa e para.
if not exist "%~dp0TechInfoCare.Gui.ps1" goto faltam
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
set "TECHINFOCARE_SCRIPT=TechInfoCare.Gui.ps1"
for %%A in (%*) do if /i "%%~A"=="-RequireSigned" set "TECHINFOCARE_REQUIRE_SIGNED=1"
"%TECHINFOCARE_PS%" -NoProfile -NonInteractive -Command "$r = $env:TECHINFOCARE_ROOT; $s = 'Unknown'; try { $s = [string](Get-AuthenticodeSignature -LiteralPath (Join-Path $r $env:TECHINFOCARE_SCRIPT)).Status } catch { }; $p = ''; foreach ($x in 'MachinePolicy', 'UserPolicy') { $p = [string](Get-ExecutionPolicy -Scope $x); if ($p -ne 'Undefined') { break } }; if ($p -eq 'Restricted' -or ($p -eq 'AllSigned' -and $s -ne 'Valid')) { exit 5 }; if ($env:TECHINFOCARE_REQUIRE_SIGNED -eq '1' -and $s -ne 'Valid') { exit 6 }; if ($s -eq 'Valid') { exit 10 }; exit 0" >nul 2>&1
set "TECHINFOCARE_PROBE=%ERRORLEVEL%"
if "%TECHINFOCARE_PROBE%"=="5" goto politica
if "%TECHINFOCARE_PROBE%"=="6" goto assinado
set "TECHINFOCARE_POLICY=Bypass"
if "%TECHINFOCARE_PROBE%"=="10" set "TECHINFOCARE_POLICY=AllSigned"

rem A janela abre sempre como Administrador: o script se reabre pedindo a permissao (aviso do Windows). Nenhum
rem console fica visivel. O "(call )" zera o ERRORLEVEL: o start nao o zera quando consegue abrir, e um valor de antes
rem pareceria uma falha dele.
(call )
start "" "%TECHINFOCARE_PS%" -NoProfile -ExecutionPolicy %TECHINFOCARE_POLICY% -STA -WindowStyle Hidden -File "%~dp0TechInfoCare.Gui.ps1" %*
if errorlevel 1 goto naoabriu

endlocal
exit /b 0

:faltam
rem Ainda sem o PowerShell, o aviso sai nos tres idiomas do TechInfoCare.
echo.
echo   Faltam arquivos do TechInfoCare nesta pasta.
echo   Abra o TechInfoCare.zip, clique em "Extrair tudo" e depois abra
echo   o TechInfoCare.cmd que estiver na pasta nova.
echo.
echo   Some TechInfoCare files are missing from this folder.
echo   Open TechInfoCare.zip, click "Extract all" and then open
echo   TechInfoCare.cmd from the new folder.
echo.
echo   Faltan archivos de TechInfoCare en esta carpeta.
echo   Abre TechInfoCare.zip, haz clic en "Extraer todo" y luego abre
echo   TechInfoCare.cmd en la carpeta nueva.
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

:naoabriu
echo.
echo   O Windows nao abriu o PowerShell: a mensagem acima diz o motivo.
echo   Um antivirus ou uma politica do PC pode estar bloqueando.
echo.
echo   Windows did not open PowerShell: the message above says why.
echo   An antivirus or a PC policy may be blocking it.
echo.
echo   Windows no abrio PowerShell: el mensaje de arriba dice el motivo.
echo   Un antivirus o una directiva del PC puede estar bloqueandolo.
echo.
goto falhou

:falhou
pause
endlocal & exit /b 1
