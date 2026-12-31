# Tests for Install-/Uninstall-Windows.bat on fake game folders in TEMP. Copies of the two files are changed so that they look for
# Steam, GOG and Epic in test places only: no real game folder can be reached.
#   powershell -ExecutionPolicy Bypass -File test_windows_install.ps1 BUILT_FOLDER   (the extracted archive, 30FPSGrassWaterFix)
param([string]$Src)
$ErrorActionPreference='Stop'; $script:P=0; $script:Bad=0; $id=[guid]::NewGuid().ToString('N').Substring(0,8)
$T=Join-Path $env:TEMP "gwf-test-$id"; $K="HKCU:\Software\GWFTest$id"; $Asi='KCDGrassWater.asi'; $E='Win64MasterMasterEpicPGO'; $u=New-Object Text.UTF8Encoding $false
New-Item -ItemType Directory $T | Out-Null; New-Item -Force $K | Out-Null
function Check($n,$c){ if($c){$script:P++;"  ok   $n"}else{$script:Bad++;"  FAIL $n"; ($script:Out -split "`r?`n" | Select-Object -Last 12 | % {"       | $_"})} }
function Game($d,$bin='Win64'){ New-Item -ItemType Directory -Force "$d\Bin\$bin","$d\Bin\Win64Shared","$d\Engine","$d\Data" | Out-Null; [IO.File]::WriteAllText("$d\Bin\$bin\KingdomCome.exe",'exe') }
function Pack($d){ New-Item -ItemType Directory -Force $d | Out-Null; Copy-Item "$T\pkg\*" $d -Recurse }
function Run($bat,$arg){   # paths go in as variables, so a % in them arrives as it is
  $env:GWF_BAT=$bat; $env:GWF_ARG=$arg; $a=if($arg){' "!GWF_ARG!"'}else{''}
  $i=New-Object Diagnostics.ProcessStartInfo 'cmd.exe',"/v:on /d /c `"`"!GWF_BAT!`"$a <nul >`"$T\out.txt`" 2>&1`""; $i.UseShellExecute=$false
  $p=[Diagnostics.Process]::Start($i); $p.WaitForExit(); $script:RC=$p.ExitCode; $script:Out=[IO.File]::ReadAllText("$T\out.txt") }
function Has($d){ (Test-Path -LiteralPath "$d\$Asi") -and (Test-Path -LiteralPath "$d\version.dll") }
function Only($d){ ((Get-ChildItem -LiteralPath $d | % Name) -join ',') -eq 'KingdomCome.exe' }
try {
  Copy-Item $Src "$T\pkg" -Recurse
  foreach($n in 'Install','Uninstall'){ $f="$T\pkg\$n-Windows.bat"
    $b=[IO.File]::ReadAllText($f).Replace('HKCU\Software\Valve\Steam',"HKCU\Software\GWFTest$id\Steam").Replace('HKLM\SOFTWARE\WOW6432Node\Valve\Steam',"HKCU\Software\GWFTest$id\SteamLM").Replace('%ProgramFiles(x86)%',"$T\none").Replace('%ProgramFiles%',"$T\none").Replace('%ProgramData%',"$T\pd").Replace('HKLM\SOFTWARE\WOW6432Node\GOG.com\Games',"HKCU\Software\GWFTest$id\GOG").Replace('HKLM\SOFTWARE\GOG.com\Games',"HKCU\Software\GWFTest$id\GOG2").Replace('imagename eq KingdomCome.exe','imagename eq GWFTest.exe')   # a real game that runs meanwhile does not matter
    if($b -match 'Valve\\|%ProgramFiles|%ProgramData|GOG\.com\\'){ throw "a real place is left in $f" }; [IO.File]::WriteAllText($f,$b) }
  $In="$T\pkg\Install-Windows.bat"; $Un="$T\pkg\Uninstall-Windows.bat"
  Run $In; Check 'no game anywhere: says so' ($RC -eq 1 -and $Out -match 'not found\. Drag')
  $g="$T\a b (x86) & c\KCD"; Game $g; Run $In $g; Check 'dragged folder with spaces, brackets and &' ($RC -eq 0 -and (Has "$g\Bin\Win64"))
  Run "$g\30FPSGrassWaterFix-Uninstall.bat"; Check 'uninstall from the game folder' ($RC -eq 0 -and (Only "$g\Bin\Win64") -and -not (Test-Path -LiteralPath "$g\30FPSGrassWaterFix-Uninstall.bat"))
  $h1="$T\own1"; $h2="$T\own2\steamapps\common\KingdomComeDeliverance"; Game $h1; Game $h2; Run $In $h1; Run $In $h2; Remove-Item "$h1\Bin\Win64\KingdomCome.exe"
  New-Item -Force "$K\Steam" | Out-Null; New-ItemProperty "$K\Steam" SteamPath -Value "$T\own2".Replace('\','/') | Out-Null
  Run "$h1\30FPSGrassWaterFix-Uninstall.bat"; Check 'uninstaller in a folder without the game: error, the other copy stays as it is' ($RC -eq 1 -and (Has "$h2\Bin\Win64") -and (Test-Path "$h2\30FPSGrassWaterFix-Uninstall.bat")); Remove-Item "$K\Steam" -Recurse
  $g="$T\par"; Game $g; Run $In $g; New-Item -ItemType Directory "$g\old" | Out-Null; Copy-Item "$g\30FPSGrassWaterFix-Uninstall.bat" "$g\old\"; Run "$g\old\30FPSGrassWaterFix-Uninstall.bat"; Check 'uninstaller moved into a folder below the game: error, the game stays as it is' ($RC -eq 1 -and (Has "$g\Bin\Win64"))
  $g="$T\100%Safe %S"; Game $g; Run $In $g; $r1=$RC; $h=Has "$g\Bin\Win64"; Run "$g\30FPSGrassWaterFix-Uninstall.bat"; Check 'folder name with %S: install and uninstall' ($r1 -eq 0 -and $h -and $RC -eq 0 -and (Only "$g\Bin\Win64"))
  $g="$T\br"; Game $g 'Win64 (2)'; Run $In $g; $r1=$RC; Set-Content "$g\Bin\Win64 (2)\Other.asi" p; Run $Un $g; $r2=$RC; $o=$Out; Remove-Item "$g\Bin\Win64 (2)\Other.asi"; Run $Un $g; Check 'exe folder with brackets in its name' ($r1 -eq 0 -and $r2 -eq 0 -and $o -match 'left in place' -and $RC -eq 0 -and (Only "$g\Bin\Win64 (2)"))
  $g="$T\hl2"; Game $g; $li='Ultimate-ASI-Loader-LICENSE.txt'; $uf='30FPSGrassWaterFix-Uninstall.bat'; Set-Content "$T\hl2l.txt" mine; Set-Content "$T\hl2u.txt" mine; New-Item -ItemType HardLink -Path "$g\Bin\Win64\$li" -Target "$T\hl2l.txt" | Out-Null; New-Item -ItemType HardLink -Path "$g\$uf" -Target "$T\hl2u.txt" | Out-Null; Run $In $g; Check 'licence and uninstaller that are links: the other place is not changed' ($RC -eq 0 -and (Get-Content "$T\hl2l.txt") -eq 'mine' -and (Get-Content "$T\hl2u.txt") -eq 'mine' -and (Has "$g\Bin\Win64") -and (Get-Item "$g\$uf").Length -gt 1000)
  $g="$T\sl"; Game $g; Set-Content "$T\sl.txt" mine; cmd /c mklink "$g\Bin\Win64\$Asi" "$T\sl.txt" 2>&1 | Out-Null; cmd /c mklink "$g\Bin\Win64\version.dll" "$T\gone.dll" 2>&1 | Out-Null; $made=(Get-Item "$g\Bin\Win64\$Asi" -ErrorAction SilentlyContinue).LinkType -eq 'SymbolicLink'; if (-not $made) { '       no right to make symbolic links here' }; Run $In $g; Check 'symbolic links, one to a missing file: replaced, the other place is not changed' ($made -and $RC -eq 0 -and (Get-Content "$T\sl.txt") -eq 'mine' -and -not (Test-Path "$T\gone.dll") -and (Has "$g\Bin\Win64") -and -not (Get-Item "$g\Bin\Win64\version.dll").LinkType)
  $g="$T\sg"; Game $g; Copy-Item "$T\pkg\install\version.dll" "$T\sg.dll"; cmd /c mklink "$g\Bin\Win64\version.dll" "$T\sg.dll" 2>&1 | Out-Null; Run $In $g; Check 'version.dll that is a link to a good file stays' ($RC -eq 0 -and (Get-Item "$g\Bin\Win64\version.dll").LinkType -eq 'SymbolicLink' -and (Test-Path "$T\sg.dll"))
  $g="$T\hl"; Game $g; Set-Content "$T\hl.txt" mine; New-Item -ItemType HardLink -Path "$g\Bin\Win64\$Asi" -Target "$T\hl.txt" | Out-Null; Run $In $g; Check 'a plugin file that is a link into another place: that place is not changed' ($RC -eq 0 -and (Get-Content "$T\hl.txt") -eq 'mine' -and (Has "$g\Bin\Win64"))
  Set-Content "$g\Bin\Win64\KCDDLSS.asi" d; Run $In $g; $o1=$Out; Run $Un $g; Check 'next to Native DLSS Support: no wrong promises' ($RC -eq 0 -and $o1 -match 'whether this mod or Native DLSS' -and $o1 -notmatch 'ripple fix applied' -and $Out -notmatch 'back to its original')
  $g="$T\sz"; Game $g; [IO.File]::WriteAllBytes("$g\Bin\Win64\version.dll",(New-Object byte[] (Get-Item "$T\pkg\install\version.dll").Length)); $w=[Diagnostics.Stopwatch]::StartNew(); Run $In $g; $w.Stop(); "       same size, other content: $([int]$w.Elapsed.TotalSeconds) s"; Check 'a foreign version.dll of the same size stays' ($w.Elapsed.TotalSeconds -lt 30 -and $RC -eq 0 -and $Out -match 'different file' -and [IO.File]::ReadAllBytes("$g\Bin\Win64\version.dll")[0] -eq 0)
  $g="$T\e"; Game $g $E; Game $g; Run $In "$g\Bin\$E\KingdomCome.exe"; Check 'dragged KingdomCome.exe, Epic folder wins' ($RC -eq 0 -and (Has "$g\Bin\$E") -and (Only "$g\Bin\Win64"))
  $g="$T\100% %TEMP% ^x\KCD"; Game $g; Run $In $g; Check 'dragged folder with % and ^' ($RC -eq 0 -and (Has "$g\Bin\Win64"))
  Run $Un $g; Check 'uninstall there' ($RC -eq 0 -and (Only "$g\Bin\Win64"))
  $g="$T\p"; Game $g; Pack "$T\30%20FPS%20Fix"; Run "$T\30%20FPS%20Fix\Install-Windows.bat" $g; Check 'archive in a folder with %20' ($RC -eq 0 -and (Has "$g\Bin\Win64"))
  $g="$T\x"; Game $g; Pack "$g\30FPSGrassWaterFix"; Run "$g\30FPSGrassWaterFix\Install-Windows.bat"; Check 'archive extracted into the game folder' ($RC -eq 0 -and (Has "$g\Bin\Win64"))
  Run "$g\30FPSGrassWaterFix\Uninstall-Windows.bat"; Check 'uninstall from there' ($RC -eq 0 -and (Only "$g\Bin\Win64"))
  $g="$T\z"; Game $g; Pack "$g\Bin\Win64"; Run "$g\Bin\Win64\Install-Windows.bat"; Check 'archive extracted into Bin\Win64' ($RC -eq 0 -and (Has "$g\Bin\Win64"))
  $g="$T\k2"; Game $g; New-Item -ItemType Directory "$g\Data\Levels\trosecko" -Force | Out-Null; Run $In $g; Check 'Kingdom Come 2 in a folder with another name is refused' ($RC -eq 1 -and (Only "$g\Bin\Win64"))
  $g="$T\r"; Game $g; Run $In $g; Get-ChildItem "$g\Bin\Win64" | % { $_.IsReadOnly=$true }; Run $In $g; Check 'install over read-only files' ($RC -eq 0)
  Get-ChildItem "$g\Bin\Win64" | % { $_.IsReadOnly=$true }; Run $Un $g; Check 'uninstall read-only files' ($RC -eq 0 -and (Only "$g\Bin\Win64"))
  $g="$T\o"; Game $g; Run $In $g; $h=[IO.File]::Open("$g\Bin\Win64\version.dll",'Open','Read','Read'); try { Run $Un $g } finally { $h.Close() }
  Check 'loader in use: error instead of Done' ($RC -eq 1 -and $Out -match 'Could not delete' -and $Out -notmatch 'Done\.' -and (Test-Path "$g\Bin\Win64\version.dll"))
  $g="$T\k"; Game $g; Run $In $g; Set-Content "$g\Bin\Win64\KCDPerf.asi" p; Run $Un $g; Check 'another plugin mod keeps the loader' ($RC -eq 0 -and -not (Test-Path "$g\Bin\Win64\$Asi") -and (Test-Path "$g\Bin\Win64\version.dll"))
  Remove-Item "$g\Bin\Win64\KCDPerf.asi"; Run $In $g; New-Item -ItemType Directory "$g\Bin\Win64\plugins\a\b" | Out-Null; Set-Content "$g\Bin\Win64\plugins\a\b\Other.asi" p; Run $Un $g; Check 'another plugin in a folder below keeps the loader' ($RC -eq 0 -and (Test-Path "$g\Bin\Win64\version.dll"))
  $g="$T\v"; Game $g; Set-Content "$g\Bin\Win64\version.dll" other; Run $In $g; Run $Un $g; Check 'a foreign version.dll stays' ((Get-Content "$g\Bin\Win64\version.dll") -eq 'other' -and -not (Test-Path "$g\Bin\Win64\$Asi"))
  $g="$T\up"; Game $g; foreach($f in 'KCDGrassFix.asi','KCDWater.asi','KCDGrassFix.asi.off'){ Set-Content "$g\Bin\Win64\$f" old }; Set-Content "$g\Bin\Win64\KCDWater.ini" 'mode 0'; Run $In $g
  Check 'update from 1.1.0, setting kept' ($RC -eq 0 -and -not (Get-ChildItem "$g\Bin\Win64" | ? {$_.Name -match '^KCD(GrassFix|Water)\.'}) -and (Get-Content "$g\Bin\Win64\KCDGrassWater.ini") -eq 'mode 0')
  $l="$T\Lib 50% "+[char]0x00FC; $g="$l\steamapps\common\KingdomComeDeliverance"; Game $g; New-Item -ItemType Directory -Force "$T\Steam\steamapps" | Out-Null; New-Item -Force "$K\Steam" | Out-Null; New-ItemProperty "$K\Steam" SteamPath -Value "$T\Steam".Replace('\','/') | Out-Null
  [IO.File]::WriteAllText("$T\Steam\steamapps\libraryfolders.vdf","`"libraryfolders`"`n{`n`t`"1`"`n`t{`n`t`t`"path`"`t`t`"$($l.Replace('\','\\'))`"`n`t}`n}`n",$u)
  Run $In; Check 'found through Steam, library with % and an umlaut' ($RC -eq 0 -and (Has "$g\Bin\Win64")); Remove-Item "$K\Steam" -Recurse
  Run $Un $g; New-Item -Force "$K\SteamLM" | Out-Null; New-ItemProperty "$K\SteamLM" InstallPath -Value "$T\Steam" | Out-Null; Run $In; Check 'found through Steam for all users (run as another administrator)' ($RC -eq 0 -and (Has "$g\Bin\Win64"))
  Run $Un $g; Run $In "$T\k2"; Check 'a dragged folder that is not the game: error, the Steam copy stays as it is' ($RC -eq 1 -and (Only "$g\Bin\Win64")); Remove-Item "$K\SteamLM" -Recurse
  $g2="$T\GOG\Kingdom Come Deliverance II"; Game $g2; New-Item -Force "$K\GOG\101" | Out-Null; New-ItemProperty "$K\GOG\101" path -Value $g2 | Out-Null
  $g="$T\GOG 5% Games\KCD"; Game $g; New-Item -Force "$K\GOG\171" | Out-Null; New-ItemProperty "$K\GOG\171" path -Value $g | Out-Null; Run $In; Check 'found through GOG, not the Kingdom Come 2 next to it' ($RC -eq 0 -and (Has "$g\Bin\Win64") -and (Only "$g2\Bin\Win64")); Remove-Item "$K\GOG" -Recurse
  $g="$T\Epic, 5% (x86)\"+[char]0x0644+[char]0x0639+"\KCD"; Game $g $E; $m="$T\pd\Epic\EpicGamesLauncher\Data\Manifests"; New-Item -ItemType Directory -Force $m | Out-Null
  [IO.File]::WriteAllText("$m\BB.item","{`r`n`t`"InstallLocation`": `"$($g.Replace('\','\\'))`",`r`n`t`"AppName`": `"Eel`"`r`n}",$u); Run $In; Check 'found through Epic, comma and Arabic letters' ($RC -eq 0 -and (Has "$g\Bin\$E"))
} finally { Get-ChildItem $T -Recurse -File -ErrorAction SilentlyContinue | ? IsReadOnly | % { $_.IsReadOnly=$false }; Remove-Item -Recurse -Force $T,$K -ErrorAction SilentlyContinue }
"passed $script:P, failed $script:Bad"; exit [int]($script:Bad -gt 0)
