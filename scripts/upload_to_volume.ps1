<#
.SYNOPSIS
    Uploads the STG_EHP CSV files to the Unity Catalog landing volume,
    one sub-folder per source table (e.g. /PATN/, /VIST/, /INVN/).

.DESCRIPTION
    - Single-file tables (STG_EHP__XXXX.csv) and multi-part tables
      (STG_EHP__XXXX/STG_EHP__XXXX_n.csv) are both routed to /<XXXX>/.
    - STG_EHP__TMMD.csv is skipped: it duplicates TMMD_1..4 (see docs/decisions.md, ADR-002).
    - INVN (98 files, ~6.4 GB) is uploaded in batches (INVN_<batch>_<n>.csv),
      controlled by -InvnBatches (see docs/decisions.md, ADR-001).

.PREREQUISITES
    Databricks CLI installed and authenticated:
        winget install Databricks.DatabricksCLI
        databricks auth login --host https://<your-workspace>.cloud.databricks.com

.EXAMPLE
    # All tables + INVN batch 1
    .\scripts\upload_to_volume.ps1 -SourceDir "D:\data\STG_EHP_DATASET"

.EXAMPLE
    # Only INVN batches 2 and 3 (incremental load)
    .\scripts\upload_to_volume.ps1 -SourceDir "D:\data\STG_EHP_DATASET" -InvnBatches 2,3 -OnlyInvn
#>
param(
    [Parameter(Mandatory = $true)]
    [string]$SourceDir,

    [string]$VolumePath = "dbfs:/Volumes/health_ehp/landing/stg_ehp_raw",

    [int[]]$InvnBatches = @(1),

    [switch]$OnlyInvn,

    [string]$Profile = "DEFAULT"
)

$ErrorActionPreference = "Stop"

# Files intentionally not loaded (documented in docs/decisions.md)
$excluded = @("STG_EHP__TMMD.csv")

$files = Get-ChildItem -Path $SourceDir -Filter "STG_EHP__*.csv" -Recurse -File | Sort-Object FullName
$uploaded = 0
$bytes = 0
$createdDirs = @{}

foreach ($file in $files) {
    if ($excluded -contains $file.Name) {
        Write-Host "SKIP   $($file.Name) (duplicate file)" -ForegroundColor Yellow
        continue
    }

    if ($file.Name -notmatch '^STG_EHP__([A-Z]{4})') { continue }
    $table = $Matches[1]

    if ($table -eq "INVN") {
        if ($file.Name -match '^STG_EHP__INVN_(\d+)_') {
            if ($InvnBatches -notcontains [int]$Matches[1]) { continue }
        }
    }
    elseif ($OnlyInvn) {
        continue
    }

    # `fs cp` does not create parent folders in a volume: create the table folder once
    if (-not $createdDirs.ContainsKey($table)) {
        databricks fs mkdir "$VolumePath/$table" --profile $Profile
        if ($LASTEXITCODE -ne 0) { throw "Could not create folder: $VolumePath/$table" }
        $createdDirs[$table] = $true
    }

    $target = "$VolumePath/$table/$($file.Name)"
    Write-Host ("UPLOAD {0,-28} -> {1}" -f $file.Name, $target)

    databricks fs cp "$($file.FullName)" "$target" --overwrite --profile $Profile
    if ($LASTEXITCODE -ne 0) { throw "Upload failed: $($file.Name)" }

    $uploaded++
    $bytes += $file.Length
}

Write-Host ("`nDone: {0} files, {1:N2} GB uploaded." -f $uploaded, ($bytes / 1GB)) -ForegroundColor Green
