# 运行离线回归。可传 -Godot 指定 Godot 4.8 控制台程序。
[CmdletBinding()]
param(
    [string]$Godot,
    [ValidatePattern('^[a-zA-Z0-9_-]+$')]
    [string]$ReportName = ('verify_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
)
$ErrorActionPreference = 'Stop'
$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
if (-not $Godot) {
    $local = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
    if (Test-Path -LiteralPath $local -PathType Leaf) {
        $Godot = $local
    } else {
        $Godot = (Get-Command godot -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    }
}
$report = Join-Path $project "audits/$ReportName"
$logs = Join-Path $report 'logs'
New-Item -ItemType Directory -Path $logs -Force | Out-Null
New-Item -ItemType File -Path (Join-Path $report '.gdignore') -Force | Out-Null
$suites = [ordered]@{
    headless_verify = 'HEADLESS VERIFICATION PASSED \(0 ERRORS\)'
    regression_test_v1 = 'REGRESSION SUMMARY: PASSED=[1-9]\d*\s+FAILED=0'
    interaction_test = 'INTERACTION PASSED=[1-9]\d*\s+FAILED=0'
    assembly_flow_test = 'ASSEMBLY FLOW PASSED=[1-9]\d*\s+FAILED=0'
    quiz_flow_test = 'QUIZ FLOW PASSED=[1-9]\d*\s+FAILED=0'
    workbench_exam_test = 'WORKBENCH EXAM TEST SUMMARY: PASSED=[1-9]\d*\s+FAILED=0'
    transport_test = '结果：\s*[1-9]\d* 通过 / 0 失败'
    navigation_test = 'NAVIGATION PASSED=[1-9]\d*\s+FAILED=0'
    pick_surface_test = 'PICK_CLICKS QUIZ=4/4 INSPECTOR=6/6'
}
$issues = 'ERROR:|WARNING:|\[FAIL\]|ObjectDB instances leaked|RID allocations|FAILED=[1-9]'
$importLog = Join-Path $logs 'import.log'
& $Godot --headless --path $project --import --quit *> $importLog
if ($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $importLog -Pattern $issues -Quiet)) {
    throw "项目导入异常，请查看 $importLog"
}
$summary = [ordered]@{}
foreach ($suite in $suites.Keys) {
    $log = Join-Path $logs "$suite.log"
    $arguments = @('--headless', '--path', $project, '--quit-after', '1400', '--script', "res://scripts/tools/$suite.gd")
    if ($suite -eq 'headless_verify') {
        $arguments += @('--', '--audit-subdir', $ReportName)
    }
    & $Godot @arguments *> $log
    $code = $LASTEXITCODE
    $marker = Select-String -LiteralPath $log -Pattern $suites[$suite] | Select-Object -Last 1
    $bad = Select-String -LiteralPath $log -Pattern $issues -Quiet
    $ok = ($code -eq 0 -and $null -ne $marker -and -not $bad)
    $summary[$suite] = [ordered]@{ ok = $ok; exitCode = $code; summary = ([string]$marker.Line).Trim() }
    if ($ok) {
        Write-Output "PASS $suite $($summary[$suite].summary)"
    } else {
        Write-Output "FAIL $suite $log"
    }
}
$summary | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $report 'verification.json') -Encoding utf8
if ($summary.Values | Where-Object { -not $_.ok }) {
    throw "有未通过的检查，日志目录 $logs"
}
Write-Output "验证完成 $report"
