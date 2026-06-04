@echo off
title 抖音屏蔽工具 v3
set "LOG=%TEMP%\douyin_blocker_install.log"
echo [%date% %time%] === START === > "%LOG%"

:: ============ 📅 阻断时间（在这里修改！）============
set "H1=12"
set "M1=00"
set "H2=18"
set "M2=40"
:: ====================================================

set "T1=%H1%:%M1%"
set "T2=%H2%:%M2%"
set "PS=%APPDATA%\DouyinBlocker\douyin_block.ps1"
echo [%time%] Config: H1=%H1% M1=%M1% H2=%H2% M2=%M2% >> "%LOG%"
echo [%time%] PS path: %PS% >> "%LOG%"

:: ============ 管理员提权 ============
echo [%time%] Checking admin... >> "%LOG%"
net session >nul 2>&1
if errorlevel 1 (
    echo [%time%] Not admin, elevating... >> "%LOG%"
    echo 正在请求管理员权限，请在弹出的 UAC 窗口点击"是"...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process '%~f0' -Verb RunAs" >> "%LOG%" 2>&1
    echo [%time%] Elevation exit code: %errorlevel% >> "%LOG%"
    exit /b
)
echo [%time%] Admin OK >> "%LOG%"

:: ============ 提取并运行嵌入的 PowerShell 脚本 ============
echo [%time%] Extracting PS1... >> "%LOG%"
mkdir "%APPDATA%\DouyinBlocker" >nul 2>&1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$bat=gc '%~f0' -Raw -Enc UTF8;$a=$bat.LastIndexOf('___PS1_BEGIN___');$a=$bat.IndexOf([char]10,$a)+1;$b=$bat.LastIndexOf('___PS1_END___');$s=$bat.Substring($a,$b-$a).Trim();$s=$s.Replace('__H1__','%H1%').Replace('__M1__','%M1%').Replace('__H2__','%H2%').Replace('__M2__','%M2%');sc '%PS%' $s -Enc UTF8;& '%PS%' -BatPath '%~f0'"
echo [%time%] PS exit code: %errorlevel% >> "%LOG%"
pause
exit /b 0

:: ====================================================================
::  以下是嵌入的 PowerShell 脚本数据块
___PS1_BEGIN___
param($BatPath='')
$ErrorActionPreference='Stop'
$ps1="$env:APPDATA\DouyinBlocker\douyin_block.ps1"
$t1="{0:D2}:{1:D2}" -f [int]__H1__,[int]__M1__
$t2="{0:D2}:{1:D2}" -f [int]__H2__,[int]__M2__

Write-Host ''
Write-Host '=============================================='
Write-Host '  抖音屏蔽工具 v3'
Write-Host "  阻断时段: $t1 -- $t2"
Write-Host '=============================================='
Write-Host ''

$installed=(cmd /c 'schtasks /query /tn DouyinBlock_Enable 2>nul') -match 'DouyinBlock_Enable'
if($installed){Write-Host '[状态] 已安装'}else{Write-Host '[状态] 未安装'}
Write-Host ''

if(-not $installed){
    Write-Host '首次使用，即将自动安装...'
    Start-Sleep -Seconds 2
    $choice='1'
}else{
    Write-Host '┌──────────────────────────────────────┐'
    Write-Host '│  [1] 安装/更新 (修改时间后选此项)      │'
    Write-Host '│  [2] 立即屏蔽                          │'
    Write-Host '│  [3] 立即解除                          │'
    Write-Host '│  [4] 卸载                              │'
    Write-Host '│  [0] 退出                              │'
    Write-Host '└──────────────────────────────────────┘'
    Write-Host ''
    $choice=Read-Host '请选择'
}

# Generate the worker .ps1 that scheduled tasks will call
$workerScript=@"
param(`$Action='Auto')
`$ErrorActionPreference='Stop'
`$HostsPath="`$env:SystemRoot\System32\drivers\etc\hosts"
`$MS='#---dy-block-v3---';`$ME='#---dy-end-v3---'
`$BS=[TimeSpan]::new("$t1".Split(':')[0],"$t1".Split(':')[1],0)
`$BE=[TimeSpan]::new("$t2".Split(':')[0],"$t2".Split(':')[1],0)
`$Domains=@('douyin.com','www.douyin.com','live.douyin.com','creator.douyin.com','m.douyin.com','webcast.douyin.com')
function IsBlockTime{`$t=[DateTime]::UtcNow.AddHours(8).TimeOfDay;return (`$t -ge `$BS)-and(`$t -lt `$BE)}
function Block{
  `$l=@(gc `$HostsPath -Enc UTF8 -EA 0)
  `$r=@();`$b=0
  foreach(`$x in `$l){
    if(`$x.Trim()-eq`$MS){`$b=1;continue}
    if(`$x.Trim()-eq`$ME){`$b=0;continue}
    if(`$b){continue}
    `$h=0;foreach(`$d in `$Domains){if(`$x -match [regex]::Escape(`$d)){`$h=1;break}}
    if(-not`$h){`$r+=`$x}
  }
  while(`$r.Count -gt 0 -and `$r[-1].Trim()-eq''){`$r=`$r[0..(`$r.Count-2)]}
  `$r+='';`$r+=`$MS
  foreach(`$d in `$Domains){`$r+="127.0.0.1 `$d"}
  `$r+=`$ME
  `$c=`$r -join [Environment]::NewLine
  sc `$HostsPath `$c -Enc UTF8 -NoNew
  Add-Content "`$env:TEMP\douyin_blocker_v3.log" "[`$(Get-Date -F 'yyyy-MM-dd HH:mm:ss')] BLOCK" -Enc UTF8
}
function Unblock{
  `$l=@(gc `$HostsPath -Enc UTF8 -EA 0)
  `$r=@();`$b=0
  foreach(`$x in `$l){
    if(`$x.Trim()-eq`$MS){`$b=1;continue}
    if(`$x.Trim()-eq`$ME){`$b=0;continue}
    if(`$b){continue}
    `$h=0;foreach(`$d in `$Domains){if(`$x -match [regex]::Escape(`$d)){`$h=1;break}}
    if(-not`$h){`$r+=`$x}
  }
  `$c=`$r -join [Environment]::NewLine
  sc `$HostsPath `$c -Enc UTF8 -NoNew
  Add-Content "`$env:TEMP\douyin_blocker_v3.log" "[`$(Get-Date -F 'yyyy-MM-dd HH:mm:ss')] UNBLOCK" -Enc UTF8
}
switch(`$Action){
  'Block'{Block}
  'Unblock'{Unblock}
  'Auto'{if(IsBlockTime){Block}else{Unblock}}
}
"@
$workerScript | Set-Content -Path $ps1 -Encoding UTF8

switch($choice){
  '0'{exit 0}
  '2'{
    Write-Host '正在屏蔽...'
    & $ps1 -Action Block
    Write-Host '完成！'
  }
  '3'{
    Write-Host '正在解除...'
    & $ps1 -Action Unblock
    Write-Host '完成！'
  }
  '4'{
    Write-Host '正在卸载...'
    cmd /c 'schtasks /delete /tn DouyinBlock_Enable /f 2>nul'
    cmd /c 'schtasks /delete /tn DouyinBlock_Disable /f 2>nul'
    cmd /c 'schtasks /delete /tn DouyinBlock_Startup /f 2>nul'
    & $ps1 -Action Unblock
    Remove-Item "$env:APPDATA\DouyinBlocker" -Recurse -Force -EA 0
    Write-Host '卸载完成！'
  }
  default {
    Write-Host '[1/3] 清理旧任务...'
    cmd /c 'schtasks /delete /tn DouyinBlock_Enable /f 2>nul'
    cmd /c 'schtasks /delete /tn DouyinBlock_Disable /f 2>nul'
    cmd /c 'schtasks /delete /tn DouyinBlock_Startup /f 2>nul'
    Write-Host '  OK'

    Write-Host '[2/3] 创建计划任务...'
    $act='cmd /c powershell -NoProfile -EP Bypass -W Hidden -File ' + $ps1 + ' -Action'
    $r=cmd /c "schtasks /create /tn DouyinBlock_Enable /tr `"$act Block`" /sc daily /st $t1 /f 2>&1"
    if($LASTEXITCODE -eq 0){Write-Host "  OK Enable  ($t1 屏蔽)"}else{Write-Host "  失败! Enable: $r"}
    $r=cmd /c "schtasks /create /tn DouyinBlock_Disable /tr `"$act Unblock`" /sc daily /st $t2 /f 2>&1"
    if($LASTEXITCODE -eq 0){Write-Host "  OK Disable ($t2 解除)"}else{Write-Host "  失败! Disable: $r"}
    $r=cmd /c "schtasks /create /tn DouyinBlock_Startup /tr `"$act Auto`" /sc onlogon /f 2>&1"
    if($LASTEXITCODE -eq 0){Write-Host '  OK Startup (登录校准)'}else{Write-Host "  失败! Startup: $r"}

    Write-Host '[3/3] 校准当前状态...'
    & $ps1 -Action Auto
    Write-Host '  OK'

    Write-Host ''
    Write-Host '=============================================='
    Write-Host "  完成！阻断时段: $t1 -- $t2"
    Write-Host '  修改时间：右键此文件 > 编辑 > 改顶部数字 > 保存 > 双击'
    Write-Host '  卸载：双击 > 选 [4]'
    Write-Host '=============================================='
  }
}
___PS1_END___
