<#
.SYNOPSIS
  code-alias.ps1(Claude Code 별칭 + pswin/pstab)을 PowerShell 7 / Windows PowerShell 5.1 프로필에 연결하고,
  프로필에 남아 있는 예전 별칭 정의를 정리한다.

.DESCRIPTION
  1. 현황 - 프로필별 연결 상태, 예전 정의, 별칭별 변경 현황(추가/교체/제거/적용됨)을 보여준다.
  2. 체크박스 메뉴 - ↑↓ 이동, Space 선택, A 전체 선택/해제, Enter 적용, Esc/Q 취소
  3. 적용
     - 연결: 프로필 끝에 code-alias.ps1 을 dot-source 하는 한 줄(#~/config:code-alias:source)을 넣는다.
       레포 경로가 바뀌어 있으면 그 줄을 현재 경로로 고친다.
     - 정리: 프로필 폴더의 .ps1 에 남은 예전 정의(같은 이름의 함수, 은퇴한 t*/cw*/ce* 별칭)를
       지울 줄을 먼저 보여주고 확인을 받은 뒤 지운다.
     바꾸는 파일은 처음 한 번 <파일>.bak-<시각> 으로 백업한다.

  레포를 git pull 하면 별칭도 같이 갱신된다 (프로필은 레포 파일을 가리키기만 한다).

.PARAMETER Status
  현황만 출력하고 끝낸다.

.PARAMETER Uninstall
  두 프로필에서 연결 줄(#~/config:code-alias:source)을 지운다.

.EXAMPLE
  code-alias-setup.cmd 더블클릭
  또는 powershell -ExecutionPolicy Bypass -File .\code-alias-setup.ps1 [-Status | -Uninstall]
#>
param(
  [switch]$Status,
  [switch]$Uninstall,
  # 테스트용: 프로필을 찾을 문서 폴더 (기본값은 OneDrive 리디렉션까지 반영한 내 문서)
  [string]$DocumentsPath = [Environment]::GetFolderPath('MyDocuments')
)
$ErrorActionPreference = 'Stop'

$AliasFile = Join-Path $PSScriptRoot 'code-alias.ps1'
$Marker    = '#~/config:code-alias:source'

# 예전 프로필에만 있던, 이제는 쓰지 않는 이름 — 프로필에 남아 있으면 정리 대상
$Retired = @(
  'cwasp', 'cwdsp', 'twasp', 'twdsp',   # opus 4.6 writer (+ teammate)
  'tpasp', 'tpdsp', 'toasp', 'todsp', 'tfasp', 'tfdsp',   # teammate 세션
  'ceasp', 'cedsp',                     # sonnet — cs* 로 이름이 바뀜
  '_Invoke-WithEnv'                     # 예전 헬퍼 (인자를 넘기지 못하던 버전)
)

$Profiles = @(
  [pscustomobject]@{ Key = 'pwsh'; Label = 'PowerShell 7 (pwsh)';    Path = (Join-Path $DocumentsPath 'PowerShell\Microsoft.PowerShell_profile.ps1') }
  [pscustomobject]@{ Key = 'ps5';  Label = 'Windows PowerShell 5.1'; Path = (Join-Path $DocumentsPath 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1') }
)

# ---------------------------------------------------------------------------
# 공통
# ---------------------------------------------------------------------------
function Write-Title([string]$title) {
  Write-Host ''
  Write-Host "== $title ==" -ForegroundColor Cyan
}

function Exit-Script([int]$code = 0) {
  Write-Host ''
  Read-Host 'Enter 를 누르면 창을 닫습니다' | Out-Null
  exit $code
}

function Get-SourceLine {
  $p = $AliasFile.Replace("'", "''")
  "if (Test-Path -LiteralPath '$p') { . '$p' } $Marker"
}

function Show-ManualCommands {
  Write-Title '직접 설정하려면'
  Write-Host '  # 프로필 열기 (pwsh / Windows PowerShell 각각)' -ForegroundColor DarkGray
  Write-Host '  notepad $PROFILE'
  Write-Host ''
  Write-Host '  # 맨 끝에 이 한 줄 추가' -ForegroundColor DarkGray
  Write-Host "  $(Get-SourceLine)"
}

# ---------------------------------------------------------------------------
# 텍스트 파일 — 인코딩(BOM/ANSI)과 줄바꿈을 지키며 줄 단위로 읽고 쓴다
# ---------------------------------------------------------------------------
function Get-AnsiEncoding {
  try { return [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.ANSICodePage) }
  catch { return [Text.Encoding]::Default }
}

function New-TextDoc {
  [pscustomobject]@{
    Lines    = (New-Object 'System.Collections.Generic.List[string]')
    Encoding = (New-Object Text.UTF8Encoding($true))
    Newline  = "`r`n"
  }
}

function Read-TextFile([string]$path) {
  $bytes = [IO.File]::ReadAllBytes($path)
  $bom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
  if ($bom) {
    $enc = New-Object Text.UTF8Encoding($true)
    $text = $enc.GetString($bytes, 3, $bytes.Length - 3)
  } else {
    try {
      $text = (New-Object Text.UTF8Encoding($false, $true)).GetString($bytes)
      $enc = New-Object Text.UTF8Encoding($false)
    } catch {
      $enc = Get-AnsiEncoding
      $text = $enc.GetString($bytes)
    }
  }
  $doc = New-TextDoc
  $doc.Encoding = $enc
  $doc.Newline = if ($text.Contains("`r`n") -or -not $text.Contains("`n")) { "`r`n" } else { "`n" }
  if ($text.Length -gt 0) {
    foreach ($l in ($text -split "\r?\n")) { $doc.Lines.Add($l) }
    if ($text.EndsWith("`n")) { $doc.Lines.RemoveAt($doc.Lines.Count - 1) }
  }
  $doc
}

function Write-TextFile([string]$path, $doc) {
  $text = $doc.Lines -join $doc.Newline
  if ($doc.Lines.Count -gt 0) { $text += $doc.Newline }
  [IO.File]::WriteAllText($path, $text, $doc.Encoding)
}

$script:BackedUp = @{}
function Backup-File([string]$path) {
  if ($script:BackedUp.ContainsKey($path) -or -not (Test-Path -LiteralPath $path)) { return }
  $dest = "$path.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
  Copy-Item -LiteralPath $path -Destination $dest
  $script:BackedUp[$path] = $dest
  Write-Host "  백업: $dest" -ForegroundColor DarkGray
}

# ---------------------------------------------------------------------------
# 현황 수집
# ---------------------------------------------------------------------------
# 파일 최상위에 정의된 함수들 (FunctionDefinitionAst)
function Get-TopFunctions([string]$path) {
  $tokens = $null; $errors = $null
  $ast = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)
  @($ast.FindAll({
        param($n)
        $n -is [Management.Automation.Language.FunctionDefinitionAst] -and
        $null -ne $n.Parent -and $null -ne $n.Parent.Parent -and $null -eq $n.Parent.Parent.Parent
      }, $false))
}

# missing(프로필 없음) / not(연결 안 됨) / sourced(연결됨) / stale(마커는 있는데 경로가 다름)
function Get-LinkState([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return 'missing' }
  $hits = @((Read-TextFile $path).Lines | Where-Object { $_.Contains($Marker) })
  if ($hits.Count -eq 0) { return 'not' }
  if ($hits.Count -eq 1 -and $hits[0].Trim() -eq (Get-SourceLine)) { return 'sourced' }
  return 'stale'
}

# 프로필 폴더 최상위의 .ps1 (프로필 본체 + Profile.Common.ps1 처럼 dot-source 되는 파일)
function Get-ScanFiles {
  $dirs = @($Profiles | ForEach-Object { Split-Path $_.Path -Parent } | Select-Object -Unique)
  foreach ($d in $dirs) {
    if (-not (Test-Path -LiteralPath $d)) { continue }
    Get-ChildItem -LiteralPath $d -Filter '*.ps1' -File | ForEach-Object { $_.FullName }
  }
}

function Get-State {
  $managed = @(Get-TopFunctions $AliasFile | ForEach-Object { $_.Name })
  $known = @($managed + $Retired)

  $legacy = @(foreach ($f in Get-ScanFiles) {
      if ($f -eq $AliasFile) { continue }
      foreach ($fn in Get-TopFunctions $f) {
        if ($known -contains $fn.Name) { [pscustomobject]@{ File = $f; Name = $fn.Name; Ast = $fn } }
      }
    })

  $links = @($Profiles | ForEach-Object {
      [pscustomobject]@{ Profile = $_; State = (Get-LinkState $_.Path) }
    })

  [pscustomobject]@{ Managed = $managed; Legacy = $legacy; Links = $links }
}

# 별칭별 변경 현황: + 추가 / ~ 교체 / - 제거 / = 적용됨
function Get-AliasRows($state) {
  $linked = @($state.Links | Where-Object { $_.State -eq 'sourced' }).Count -gt 0
  $public = @($state.Managed | Where-Object { -not $_.StartsWith('_') })
  $retiredFound = @($state.Legacy | Where-Object { $state.Managed -notcontains $_.Name -and -not $_.Name.StartsWith('_') } |
    ForEach-Object { $_.Name } | Select-Object -Unique)

  foreach ($name in @($public + $retiredFound)) {
    $defs = @($state.Legacy | Where-Object { $_.Name -eq $name })
    $where = (@($defs | ForEach-Object { Split-Path $_.File -Leaf } | Select-Object -Unique)) -join ', '
    if ($state.Managed -notcontains $name) { $change = 'remove' }
    elseif ($defs.Count -gt 0)             { $change = 'replace' }
    elseif ($linked)                       { $change = 'same' }
    else                                   { $change = 'add' }
    [pscustomobject]@{ Name = $name; Change = $change; Where = $where }
  }
}

# ---------------------------------------------------------------------------
# 화면
# ---------------------------------------------------------------------------
function Write-Badge([string]$state, [string]$extra = '') {
  switch ($state) {
    'sourced' { Write-Host '= sourced' -ForegroundColor DarkGray -NoNewline }
    'not'     { Write-Host '+ not sourced' -ForegroundColor Cyan -NoNewline }
    'missing' { Write-Host '+ no profile' -ForegroundColor Cyan -NoNewline }
    'stale'   { Write-Host '~ stale path' -ForegroundColor Yellow -NoNewline }
    'clean'   { Write-Host '= clean' -ForegroundColor DarkGray -NoNewline }
    'legacy'  { Write-Host "~ $extra" -ForegroundColor Yellow -NoNewline }
    'add'     { Write-Host '+ 추가' -ForegroundColor Cyan -NoNewline }
    'replace' { Write-Host '~ 교체' -ForegroundColor Yellow -NoNewline }
    'remove'  { Write-Host '- 제거' -ForegroundColor Red -NoNewline }
    'same'    { Write-Host '= 적용됨' -ForegroundColor DarkGray -NoNewline }
    default   { Write-Host "? $state" -ForegroundColor DarkGray -NoNewline }
  }
}

function Show-Dashboard($state) {
  Write-Host "  별칭 파일: $AliasFile" -ForegroundColor DarkGray

  Write-Title '프로필 연결'
  foreach ($l in $state.Links) {
    Write-Host ('  {0,-24} ' -f $l.Profile.Label) -NoNewline
    Write-Badge $l.State
    Write-Host "  $($l.Profile.Path)" -ForegroundColor DarkGray
  }

  Write-Title '프로필에 남은 예전 정의'
  if ($state.Legacy.Count -eq 0) {
    Write-Host '  ' -NoNewline; Write-Badge 'clean'; Write-Host ''
  } else {
    foreach ($g in ($state.Legacy | Group-Object File)) {
      Write-Host ('  {0}' -f $g.Name) -ForegroundColor Yellow
      Write-Host ('    {0}' -f (($g.Group | ForEach-Object Name) -join ' ')) -ForegroundColor DarkGray
    }
  }

  Write-Title '별칭 변경 현황 (레포 기준)'
  foreach ($r in Get-AliasRows $state) {
    Write-Host ('  {0,-8} ' -f $r.Name) -NoNewline
    Write-Badge $r.Change
    if ($r.Where) { Write-Host "   지금: $($r.Where)" -ForegroundColor DarkGray } else { Write-Host '' }
  }
}

# ---------------------------------------------------------------------------
# 메뉴
# ---------------------------------------------------------------------------
function Get-MenuItems($state) {
  $items = foreach ($l in $state.Links) {
    [pscustomobject]@{
      Kind = 'link'; Profile = $l.Profile; Label = "$($l.Profile.Label) 프로필에 연결"
      Badge = $l.State; Extra = ''; Default = ($l.State -ne 'sourced')
    }
  }
  $files = @($state.Legacy | ForEach-Object File | Select-Object -Unique).Count
  $items += [pscustomobject]@{
    Kind = 'cleanup'; Profile = $null; Label = '프로필의 예전 별칭 정의 정리'
    Badge = $(if ($state.Legacy.Count -eq 0) { 'clean' } else { 'legacy' })
    Extra = "정의 $($state.Legacy.Count)개 / 파일 $files 개"; Default = ($state.Legacy.Count -gt 0)
  }
  $items
}

function Test-InteractiveConsole {
  try { return -not [Console]::IsInputRedirected -and $Host.Name -eq 'ConsoleHost' }
  catch { return $false }
}

function Select-Checkbox($state, $items) {
  $checked = @($items | ForEach-Object { $_.Default })
  $cursor = 0
  while ($true) {
    Clear-Host
    Write-Host '== Claude Code 별칭 + pswin/pstab (PowerShell) ==' -ForegroundColor Cyan
    Show-Dashboard $state
    Write-Title '적용할 항목'
    Write-Host '  ↑↓ 이동   Space 선택/해제   A 전체 선택/해제   Enter 적용   Esc/Q 취소' -ForegroundColor DarkGray
    Write-Host ''
    for ($i = 0; $i -lt $items.Count; $i++) {
      $box = if ($checked[$i]) { '[x]' } else { '[ ]' }
      $mark = if ($i -eq $cursor) { '>' } else { ' ' }
      $color = if ($i -eq $cursor) { 'Yellow' } else { 'Gray' }
      Write-Host (' {0} {1} {2,-36} ' -f $mark, $box, $items[$i].Label) -ForegroundColor $color -NoNewline
      Write-Badge $items[$i].Badge $items[$i].Extra
      Write-Host ''
    }

    $key = [Console]::ReadKey($true)
    switch ($key.Key) {
      'UpArrow'   { $cursor = ($cursor - 1 + $items.Count) % $items.Count }
      'DownArrow' { $cursor = ($cursor + 1) % $items.Count }
      'Spacebar'  { $checked[$cursor] = -not $checked[$cursor] }
      'A' {
        $all = -not ($checked -contains $false)
        for ($i = 0; $i -lt $checked.Count; $i++) { $checked[$i] = -not $all }
      }
      'Enter'  { return @(for ($i = 0; $i -lt $items.Count; $i++) { if ($checked[$i]) { $items[$i] } }) }
      'Escape' { return }
      'Q'      { return }
    }
  }
}

# 체크박스를 쓸 수 없는 환경(ISE, 입력 리다이렉트 등)용
function Select-Fallback($state, $items) {
  Show-Dashboard $state
  $todo = @($items | Where-Object { $_.Default })
  if ($todo.Count -eq 0) { return }
  Write-Title '적용할 항목'
  foreach ($t in $todo) { Write-Host "  - $($t.Label)" }
  $answer = (Read-Host '  모두 적용할까요? [Y/N]').Trim().ToUpper()
  if ($answer -ne 'Y') { return }
  return $todo
}

# ---------------------------------------------------------------------------
# 적용 — 연결
# ---------------------------------------------------------------------------
function Remove-MarkerLines($doc) {
  for ($i = $doc.Lines.Count - 1; $i -ge 0; $i--) {
    if ($doc.Lines[$i].Contains($Marker)) { $doc.Lines.RemoveAt($i) }
  }
}

function Set-ProfileLink($prof) {
  $path = $prof.Path
  if (Test-Path -LiteralPath $path) {
    $doc = Read-TextFile $path
    Backup-File $path
  } else {
    New-Item -ItemType Directory -Force -Path (Split-Path $path -Parent) | Out-Null
    $doc = New-TextDoc
  }
  Remove-MarkerLines $doc
  while ($doc.Lines.Count -gt 0 -and $doc.Lines[$doc.Lines.Count - 1].Trim() -eq '') { $doc.Lines.RemoveAt($doc.Lines.Count - 1) }
  if ($doc.Lines.Count -gt 0) { $doc.Lines.Add('') }
  $doc.Lines.Add((Get-SourceLine))
  Write-TextFile $path $doc
  Write-Host "  [ OK ] $($prof.Label): 연결" -ForegroundColor Green
}

function Remove-ProfileLink($prof) {
  $path = $prof.Path
  if ((Get-LinkState $path) -in @('missing', 'not')) {
    Write-Host "  [ -- ] $($prof.Label): 연결되어 있지 않음" -ForegroundColor DarkGray
    return
  }
  $doc = Read-TextFile $path
  Backup-File $path
  Remove-MarkerLines $doc
  while ($doc.Lines.Count -gt 0 -and $doc.Lines[$doc.Lines.Count - 1].Trim() -eq '') { $doc.Lines.RemoveAt($doc.Lines.Count - 1) }
  Write-TextFile $path $doc
  Write-Host "  [ OK ] $($prof.Label): 연결 해제" -ForegroundColor Green
}

# ---------------------------------------------------------------------------
# 적용 — 예전 정의 정리
# ---------------------------------------------------------------------------
# 지울 줄 계획: 함수 본문 + 바로 위에 붙은 주석 블록, 그로 인해 겹친 빈 줄
function Get-CleanupPlan([string]$file, $defs) {
  $doc = Read-TextFile $file
  $n = $doc.Lines.Count
  $drop = New-Object 'bool[]' $n
  $skipped = @()

  foreach ($d in $defs) {
    $ext = $d.Ast.Extent
    $s = $ext.StartLineNumber - 1; $e = $ext.EndLineNumber - 1
    if ($e -ge $n) { $skipped += $d.Name; continue }
    $before = $doc.Lines[$s].Substring(0, [Math]::Min($ext.StartColumnNumber - 1, $doc.Lines[$s].Length))
    $after = if ($ext.EndColumnNumber - 1 -le $doc.Lines[$e].Length) { $doc.Lines[$e].Substring($ext.EndColumnNumber - 1).Trim() } else { '' }
    # 한 줄에 다른 코드와 섞여 있으면 손대지 않는다
    if ($before.Trim() -ne '' -or ($after -ne '' -and -not $after.StartsWith('#'))) { $skipped += $d.Name; continue }
    for ($i = $s; $i -le $e; $i++) { $drop[$i] = $true }
    $j = $s - 1
    while ($j -ge 0 -and $doc.Lines[$j] -match '^\s*#' -and $doc.Lines[$j] -notmatch '^\s*#requires' -and -not $doc.Lines[$j].Contains('#~/config:')) {
      $drop[$j] = $true; $j--
    }
  }

  # 지운 자리 때문에 빈 줄이 겹치면 하나만 남기고, 파일 끝 빈 줄은 지운다
  $prevKept = -1
  for ($i = 0; $i -lt $n; $i++) {
    if ($drop[$i]) { continue }
    $blank = $doc.Lines[$i].Trim() -eq ''
    if ($blank -and $prevKept -ge 0 -and $prevKept -ne $i - 1 -and $doc.Lines[$prevKept].Trim() -eq '') { $drop[$i] = $true; continue }
    if ($blank -and $prevKept -eq -1 -and $i -gt 0) { $drop[$i] = $true; continue }
    $prevKept = $i
  }
  for ($i = $n - 1; $i -ge 0; $i--) {
    if ($drop[$i]) { continue }
    if ($doc.Lines[$i].Trim() -eq '') { $drop[$i] = $true } else { break }
  }

  [pscustomobject]@{ File = $file; Doc = $doc; Drop = $drop; Skipped = $skipped; Names = @($defs | ForEach-Object Name) }
}

function Show-CleanupPreview($plan) {
  Write-Host ''
  Write-Host "  $($plan.File)" -ForegroundColor Cyan
  $last = -2
  for ($i = 0; $i -lt $plan.Doc.Lines.Count; $i++) {
    if (-not $plan.Drop[$i]) { continue }
    if ($i -ne $last + 1) { Write-Host '    ...' -ForegroundColor DarkGray }
    Write-Host ('  {0,4} - {1}' -f ($i + 1), $plan.Doc.Lines[$i]) -ForegroundColor Red
    $last = $i
  }
  if ($plan.Skipped.Count -gt 0) {
    Write-Host "    건너뜀 (다른 코드와 같은 줄): $($plan.Skipped -join ' ')" -ForegroundColor Yellow
  }
}

function Invoke-Cleanup($plan) {
  $keep = New-Object 'System.Collections.Generic.List[string]'
  for ($i = 0; $i -lt $plan.Doc.Lines.Count; $i++) { if (-not $plan.Drop[$i]) { $keep.Add($plan.Doc.Lines[$i]) } }
  Backup-File $plan.File
  $plan.Doc.Lines = $keep
  Write-TextFile $plan.File $plan.Doc
  Write-Host "  [ OK ] $(Split-Path $plan.File -Leaf): $($plan.Names.Count - $plan.Skipped.Count)개 정의 삭제" -ForegroundColor Green
  $code = @($keep | Where-Object { $_.Trim() -ne '' -and $_ -notmatch '^\s*#' })
  if ($code.Count -eq 0) {
    Write-Host '         주석만 남았습니다. 필요 없으면 이 파일과, 이 파일을 dot-source 하는 프로필 줄을 지워도 됩니다.' -ForegroundColor DarkGray
  }
}

# ---------------------------------------------------------------------------
try {
  if (-not (Test-Path -LiteralPath $AliasFile)) { throw "별칭 파일이 없습니다: $AliasFile" }

  if ($Uninstall) {
    Write-Title '연결 해제'
    foreach ($p in $Profiles) { Remove-ProfileLink $p }
    Write-Host ''
    Write-Host '  새 터미널부터 별칭이 사라집니다.' -ForegroundColor DarkGray
    Exit-Script
  }

  $state = Get-State
  if ($Status) { Show-Dashboard $state; return }

  $items = @(Get-MenuItems $state)
  $selected = @(if (Test-InteractiveConsole) { Select-Checkbox $state $items } else { Select-Fallback $state $items })
  if ($selected.Count -eq 0) {
    Write-Host ''
    Write-Host '  적용할 항목을 선택하지 않았습니다.' -ForegroundColor Yellow
    Show-ManualCommands
    Exit-Script
  }

  # 정리 먼저 (지울 줄을 보여주고 확인) — 연결 줄은 그 뒤 프로필 끝에 붙인다
  if (@($selected | Where-Object Kind -eq 'cleanup').Count -gt 0 -and $state.Legacy.Count -gt 0) {
    Write-Title '정리 미리보기 (- 줄을 지웁니다)'
    $plans = @($state.Legacy | Group-Object File | ForEach-Object { Get-CleanupPlan $_.Name $_.Group })
    foreach ($pl in $plans) { Show-CleanupPreview $pl }
    Write-Host ''
    $answer = (Read-Host '  이대로 지울까요? (파일마다 백업을 남깁니다) [Y/N]').Trim().ToUpper()
    if ($answer -eq 'Y') {
      Write-Title '정리'
      foreach ($pl in $plans) { Invoke-Cleanup $pl }
    } else {
      Write-Host '  정리를 건너뜁니다.' -ForegroundColor Yellow
    }
  }

  $links = @($selected | Where-Object Kind -eq 'link')
  if ($links.Count -gt 0) {
    Write-Title '연결'
    foreach ($l in $links) { Set-ProfileLink $l.Profile }
  }

  Write-Title '적용 후 현황'
  Show-Dashboard (Get-State)

  Write-Host ''
  Write-Host '  다음 단계' -ForegroundColor Cyan
  Write-Host '   - 새 터미널을 열거나 지금 창에서: . $PROFILE'
  Write-Host '   - 별칭 갱신은 레포만 받으면 됩니다: git -C <config> pull'
  Exit-Script
} catch {
  Write-Host ''
  Write-Host "  오류: $($_.Exception.Message)" -ForegroundColor Red
  Show-ManualCommands
  Exit-Script 1
}
