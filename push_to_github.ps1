param(
    [Parameter(Mandatory = $true)][string]$RepoName,
    [Parameter(Mandatory = $true)][string]$AuthorName,
    [Parameter(Mandatory = $true)][string]$AuthorEmail
)

$ErrorActionPreference = 'Stop'

gh auth status
if ($LASTEXITCODE -ne 0) {
    throw "GitHub authentication invalide. Lance d'abord : gh auth login -h github.com"
}

git -c user.name=$AuthorName -c user.email=$AuthorEmail commit -m "Trading research: GOLD-T EA analysis, backtests and indicators"
if ($LASTEXITCODE -ne 0) {
    throw "Commit impossible."
}

gh repo create $RepoName --private --source=. --remote=origin --push
if ($LASTEXITCODE -ne 0) {
    throw "Creation du depot ou push impossible."
}

"DEPOT CREE ET POUSSE : $RepoName (prive)"
