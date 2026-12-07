# Claude Code aliases + pswin / pstab for PowerShell.
#
# Windows 판 dotfiles.templates/.claude/.bashrc.template — 별칭 이름·모델·옵션은 그 파일이 기준이다.
# 그쪽을 바꾸면 여기도 같이 바꾼다.
#
# 설치: code-alias-setup.cmd 를 실행하면 PowerShell 7 / Windows PowerShell 5.1 프로필 끝에
# 이 파일을 dot-source 하는 한 줄(#~/config:code-alias:source)이 들어간다.
# 수동으로는 프로필에 아래 한 줄을 넣으면 된다.
#   . 'C:\path\to\config\windows\code-alias.ps1'
#
# PowerShell 7+ 와 Windows PowerShell 5.1 양쪽에서 동작해야 한다 (삼항·?? 연산자 금지).
# PowerShell alias 는 인자도 환경변수도 못 다루므로 별칭마다 함수 하나다.

# ---------------------------------------------------------------------------
# Claude Code aliases — model tier × permission mode
# ---------------------------------------------------------------------------
# 명명 규칙:
#   1글자 c… claude
#   2글자 p… opusplan / o… opus / f… fable / s… sonnet / h… haiku
#   꼬리  asp… --permission-mode auto / dsp… --dangerously-skip-permissions
#   haiku 는 --dangerously-skip-permissions 를 지원하지 않아 chasp 만 있다.
# 모든 별칭은 CLAUDE_CODE_NO_FLICKER=1 로 실행하고, 뒤에 붙인 인자는 그대로 claude 에 넘긴다.
#   예) codsp --resume   →   claude --model opus --dangerously-skip-permissions --resume

function _Invoke-ClaudeAlias {
    param([string]$Model, [string[]]$Permission, [object[]]$Rest)
    $prev = $env:CLAUDE_CODE_NO_FLICKER
    $env:CLAUDE_CODE_NO_FLICKER = '1'
    try {
        & claude --model $Model @Permission @Rest
    } finally {
        if ($null -eq $prev) { Remove-Item env:CLAUDE_CODE_NO_FLICKER -ErrorAction SilentlyContinue }
        else { $env:CLAUDE_CODE_NO_FLICKER = $prev }
    }
}

# claude plan (opusplan — plan with opus, execute with sonnet)
function cpasp { _Invoke-ClaudeAlias 'opusplan' @('--permission-mode', 'auto') $args }
function cpdsp { _Invoke-ClaudeAlias 'opusplan' @('--dangerously-skip-permissions') $args }

# claude opus edge (latest opus — coding cohesion)
function coasp { _Invoke-ClaudeAlias 'opus' @('--permission-mode', 'auto') $args }
function codsp { _Invoke-ClaudeAlias 'opus' @('--dangerously-skip-permissions') $args }

# claude fable edge (fable — frontier)
function cfasp { _Invoke-ClaudeAlias 'fable' @('--permission-mode', 'auto') $args }
function cfdsp { _Invoke-ClaudeAlias 'fable' @('--dangerously-skip-permissions') $args }

# claude explorer or executor (sonnet — well-versed work)
function csasp { _Invoke-ClaudeAlias 'sonnet' @('--permission-mode', 'auto') $args }
function csdsp { _Invoke-ClaudeAlias 'sonnet' @('--dangerously-skip-permissions') $args }

# claude haiku (haiku — light & fast; no dsp variant)
function chasp { _Invoke-ClaudeAlias 'haiku' @('--permission-mode', 'auto') $args }

# ---------------------------------------------------------------------------
# pswin / pstab — 현재(또는 지정한) 디렉토리에서 새 pwsh 창 / 탭 열기
# ---------------------------------------------------------------------------
# Windows Terminal(wt) 이 있으면 wt 로, 없으면 일반 콘솔 창으로 연다.
#   pswin [dir]   새 wt 창
#   pstab [dir]   가장 최근 wt 창의 새 탭

function _Open-PwshHere {
    param([string[]]$WtTarget, [string]$Path)
    if ($Path) {
        $resolved = Resolve-Path -LiteralPath $Path -ErrorAction SilentlyContinue
        if (-not $resolved -and $Path.StartsWith('~')) { $resolved = Resolve-Path -Path $Path -ErrorAction SilentlyContinue }
        if (-not $resolved -or -not (Test-Path -LiteralPath $resolved.ProviderPath -PathType Container)) {
            Write-Error "Directory not found: $Path"; return
        }
        $dir = $resolved.ProviderPath
    } else {
        $dir = (Get-Location).ProviderPath
    }
    if ($dir.EndsWith('\')) { $dir += '.' }   # "C:\" 가 닫는 따옴표를 이스케이프하지 않도록
    $pwsh = Join-Path $PSHOME 'pwsh.exe'   # pwsh 에서 부르면 PATH 와 상관없이 지금 그 pwsh
    if (-not (Test-Path -LiteralPath $pwsh)) { $pwsh = (Get-Command pwsh -ErrorAction SilentlyContinue).Source }
    if (-not $pwsh) { Write-Error 'pwsh not found in PATH'; return }
    # 새 창은 «방금 연 터미널» 과 같은 상태로 시작한다 — 프로필보다 먼저 PATH 를 레지스트리 기준으로 다시 만들고,
    # 호출한 셸에서 물려받은 VS Code·mise 세션 변수를 지운 뒤 프로필을 불러온다.
    # (VS Code 터미널에서 wt 로 연 창이 Path 를 잃고 WT 가 붙인 경로만 남는 일이 있어서다.
    #  -EncodedCommand 를 쓰는 건 wt 가 인자의 ';' 를 명령 구분자로 자르기 때문이다.)
    $init = @'
$m = [Environment]::GetEnvironmentVariable('Path', 'Machine')
$u = [Environment]::GetEnvironmentVariable('Path', 'User')
$env:Path = (@($PSHOME, $m, $u) | Where-Object { $_ }) -join ';'
Get-ChildItem env: | Where-Object { $_.Name -match '^(__MISE_|MISE_SHELL$|VSCODE_|TERM_PROGRAM)' } | ForEach-Object { Remove-Item "env:$($_.Name)" }
foreach ($p in @($PROFILE.AllUsersAllHosts, $PROFILE.AllUsersCurrentHost, $PROFILE.CurrentUserAllHosts, $PROFILE.CurrentUserCurrentHost)) {
    if ($p -and (Test-Path -LiteralPath $p)) { . $p }
}
'@
    $enc = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($init))
    $pwshArgs = @('-NoLogo', '-NoProfile', '-NoExit', '-EncodedCommand', $enc)
    if (Get-Command wt -ErrorAction SilentlyContinue) {
        Start-Process wt -ArgumentList ($WtTarget + @('-d', "`"$dir`"", "`"$pwsh`"") + $pwshArgs)
    } else {
        Start-Process $pwsh -WorkingDirectory $dir -ArgumentList $pwshArgs
    }
}

function pswin { param([string]$Path) _Open-PwshHere @('-w', 'new') $Path }
function pstab { param([string]$Path) _Open-PwshHere @('-w', '0', 'nt') $Path }
