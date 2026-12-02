# Hold one write turn across staging, review, commit and verification. All
# participating Local sessions must use the helper for the entire operation.
[CmdletBinding()]
param(
    [Parameter(Mandatory, Position = 0)]
    [scriptblock] $Operation
)

$ErrorActionPreference = 'Stop'
$commonDir = git --no-optional-locks rev-parse --path-format=absolute --git-common-dir
if ($LASTEXITCODE -ne 0 -or -not $commonDir) {
    throw 'Run this helper from the project checkout or an approved worktree.'
}
$lockPath = Join-Path $commonDir 'local-session-git-write.lock'
try {
    $lease = [IO.File]::Open($lockPath, [IO.FileMode]::OpenOrCreate,
        [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
} catch [IO.IOException] {
    $errorCode = $_.Exception.GetBaseException().HResult -band 0xffff
    if ($errorCode -in 11, 32, 33) {
        throw 'Another Local session holds the Git write turn. Wait for its handoff and recheck the index.'
    }
    throw
}

try {
    & $Operation
} finally {
    # Keep the shared filename stable across processes. The open handle owns the turn.
    $lease.Dispose()
}
