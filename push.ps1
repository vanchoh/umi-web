param(
    [string]$Remote = "origin",
    [string]$Branch = "main"
)

$ErrorActionPreference = "Stop"

function Invoke-Git {
    param([string[]]$GitArguments)

    & git @GitArguments
    if ($LASTEXITCODE -ne 0) {
        throw "git $($GitArguments -join ' ') failed."
    }
}

function Get-GitOutput {
    param([string[]]$GitArguments)

    $output = & git @GitArguments
    if ($LASTEXITCODE -ne 0) {
        throw "git $($GitArguments -join ' ') failed."
    }

    return ($output -join "`n").Trim()
}

$currentBranch = Get-GitOutput @("branch", "--show-current")
if ($currentBranch -ne $Branch) {
    throw "Switch to '$Branch' before publishing (currently on '$currentBranch')."
}

$status = Get-GitOutput @("status", "--porcelain", "--untracked-files=all")
if ($status) {
    throw "Commit or remove all working-tree changes before publishing."
}

$localHead = Get-GitOutput @("rev-parse", "HEAD")
$tree = Get-GitOutput @("rev-parse", "HEAD^{tree}")
$remoteRef = "refs/heads/$Branch"
$remoteResult = Get-GitOutput @("ls-remote", "--refs", $Remote, $remoteRef)
$remoteHead = ""
if ($remoteResult) {
    $remoteHead = ($remoteResult -split "\s+")[0]
}

$snapshot = Get-GitOutput @("commit-tree", $tree, "-m", "Publish snapshot")
$lease = "--force-with-lease=${remoteRef}:$remoteHead"
$pushRef = "${snapshot}:$remoteRef"
Invoke-Git @("push", $lease, $Remote, $pushRef)

Invoke-Git @("update-ref", "refs/heads/$Branch", $snapshot, $localHead)
Invoke-Git @("update-ref", "refs/remotes/$Remote/$Branch", $snapshot)

Write-Host "Published the current snapshot to $Remote/$Branch; previous branch history was replaced."
