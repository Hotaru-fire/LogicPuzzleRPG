[CmdletBinding()]
param(
	[string]$XamppRoot = "C:\xampp"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$packageRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$apiSource = Join-Path $packageRoot "rpg_api"
$sqlDump = Join-Path $packageRoot "rpg_database.sql"
$htdocs = Join-Path $XamppRoot "htdocs"
$apiDestination = Join-Path $htdocs "rpg_api"
$mysql = Join-Path $XamppRoot "mysql\bin\mysql.exe"
$mysqldump = Join-Path $XamppRoot "mysql\bin\mysqldump.exe"
$backupRoot = Join-Path $XamppRoot "backup"

function Invoke-NativeProcess {
	param(
		[string]$Executable,
		[string[]]$Arguments,
		[string]$InputFile
	)

	$quotedArguments = foreach ($argument in $Arguments) {
		'"' + $argument.Replace('"', '\"') + '"'
	}

	$startInfo = New-Object System.Diagnostics.ProcessStartInfo
	$startInfo.FileName = $Executable
	$startInfo.Arguments = $quotedArguments -join " "
	$startInfo.UseShellExecute = $false
	$startInfo.RedirectStandardOutput = $true
	$startInfo.RedirectStandardError = $true
	if (-not [string]::IsNullOrWhiteSpace($InputFile)) {
		$startInfo.RedirectStandardInput = $true
	}

	$process = New-Object System.Diagnostics.Process
	$process.StartInfo = $startInfo
	if (-not $process.Start()) {
		throw "Could not start $Executable."
	}

	$stdoutTask = $process.StandardOutput.ReadToEndAsync()
	$stderrTask = $process.StandardError.ReadToEndAsync()

	if (-not [string]::IsNullOrWhiteSpace($InputFile)) {
		$inputStream = [System.IO.File]::OpenRead($InputFile)
		try {
			$inputStream.CopyTo($process.StandardInput.BaseStream)
		}
		finally {
			$inputStream.Dispose()
			$process.StandardInput.Close()
		}
	}

	$process.WaitForExit()
	$result = [PSCustomObject]@{
		ExitCode = $process.ExitCode
		StdOut   = $stdoutTask.Result
		StdErr   = $stderrTask.Result
	}
	$process.Dispose()
	return $result
}

function Invoke-CheckedProcess {
	param(
		[string]$Executable,
		[string[]]$Arguments,
		[string]$InputFile
	)

	$result = Invoke-NativeProcess $Executable $Arguments $InputFile
	if ($result.ExitCode -ne 0) {
		$details = $result.StdErr.Trim()
		if ([string]::IsNullOrWhiteSpace($details)) {
			$details = $result.StdOut.Trim()
		}
		throw "$Executable failed with exit code $($result.ExitCode). $details"
	}
	return $result
}

if (-not (Test-Path -LiteralPath $apiSource -PathType Container)) {
	throw "The package must include an rpg_api folder beside this script: $apiSource"
}
foreach ($requiredFile in @("auth.php", "game_data.php", "save_helpers.php")) {
	if (-not (Test-Path -LiteralPath (Join-Path $apiSource $requiredFile) -PathType Leaf)) {
		throw "The bundled rpg_api folder is missing $requiredFile."
	}
}
if (-not (Test-Path -LiteralPath $sqlDump -PathType Leaf)) {
	throw "The package must include rpg_database.sql beside this script: $sqlDump"
}
if (-not (Test-Path -LiteralPath $htdocs -PathType Container)) {
	throw "XAMPP htdocs was not found at $htdocs. Check the -XamppRoot path."
}
if (-not (Test-Path -LiteralPath $mysql -PathType Leaf)) {
	throw "mysql.exe was not found at $mysql."
}
if (-not (Test-Path -LiteralPath $mysqldump -PathType Leaf)) {
	throw "mysqldump.exe was not found at $mysqldump."
}
if ((Test-Path -LiteralPath $apiDestination) -and
	-not (Get-Item -LiteralPath $apiDestination).PSIsContainer) {
	throw "The API destination exists but is not a folder: $apiDestination"
}

$sqlText = Get-Content -LiteralPath $sqlDump -Raw -Encoding UTF8
foreach ($requiredTable in @("users", "character_classes", "player_saves")) {
	$tablePattern = 'CREATE TABLE\s+`' + [regex]::Escape($requiredTable) + '`'
	if ($sqlText -notmatch $tablePattern) {
		throw "The SQL dump does not contain the expected $requiredTable table."
	}
}

$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null

$probe = Invoke-NativeProcess $mysql @(
	"--user=root",
	"--batch",
	"--skip-column-names",
	"--execute",
	"SELECT SCHEMA_NAME FROM INFORMATION_SCHEMA.SCHEMATA WHERE SCHEMA_NAME='rpg_database'"
) $null
if ($probe.ExitCode -ne 0) {
	throw "Could not connect to XAMPP MySQL. Start MySQL in the XAMPP Control Panel; this setup expects the default root account with no password. $($probe.StdErr.Trim())"
}

$databaseExisted = -not [string]::IsNullOrWhiteSpace($probe.StdOut.Trim())
$databaseBackup = Join-Path $backupRoot "rpg_database_$timestamp.sql"
$apiBackup = Join-Path $backupRoot "rpg_api_$timestamp"
$apiStage = Join-Path $htdocs "rpg_api_installing_$timestamp"
$apiExisted = Test-Path -LiteralPath $apiDestination
$databaseReplacementStarted = $false

if ($databaseExisted) {
	Write-Host "Backing up the existing rpg_database..."
	$backupResult = Invoke-CheckedProcess $mysqldump @(
		"--user=root",
		"--single-transaction",
		"--routines",
		"--triggers",
		"--result-file=$databaseBackup",
		"rpg_database"
	) $null
	if (-not (Test-Path -LiteralPath $databaseBackup -PathType Leaf) -or
		(Get-Item -LiteralPath $databaseBackup).Length -eq 0) {
		throw "The existing database backup was not created correctly."
	}
	Write-Host "Database backup saved to $databaseBackup"
}

try {
	Write-Host "Replacing rpg_database from the bundled SQL dump..."
	$databaseReplacementStarted = $true
	Invoke-CheckedProcess $mysql @(
		"--user=root",
		"--execute",
		"DROP DATABASE IF EXISTS rpg_database; CREATE DATABASE rpg_database CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
	) $null | Out-Null
	Invoke-CheckedProcess $mysql @(
		"--user=root",
		"--default-character-set=utf8mb4",
		"rpg_database"
	) $sqlDump | Out-Null

	Write-Host "Staging the bundled API files..."
	New-Item -ItemType Directory -Path $apiStage | Out-Null
	Get-ChildItem -LiteralPath $apiSource -Force | ForEach-Object {
		Copy-Item -LiteralPath $_.FullName -Destination $apiStage -Recurse -Force
	}

	if (Test-Path -LiteralPath $apiDestination) {
		Move-Item -LiteralPath $apiDestination -Destination $apiBackup
	}
	try {
		Move-Item -LiteralPath $apiStage -Destination $apiDestination
	}
	catch {
		if ((Test-Path -LiteralPath $apiBackup) -and
			-not (Test-Path -LiteralPath $apiDestination)) {
			Move-Item -LiteralPath $apiBackup -Destination $apiDestination
		}
		throw
	}

	$databaseReplacementStarted = $false
}
catch {
	$installationError = $_.Exception.Message
	if ($databaseReplacementStarted) {
		if ($databaseExisted -and (Test-Path -LiteralPath $databaseBackup -PathType Leaf)) {
			try {
				Write-Warning "Installation failed; restoring the previous database..."
				Invoke-CheckedProcess $mysql @(
					"--user=root",
					"--execute",
					"DROP DATABASE IF EXISTS rpg_database; CREATE DATABASE rpg_database CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci"
				) $null | Out-Null
				Invoke-CheckedProcess $mysql @(
					"--user=root",
					"--default-character-set=utf8mb4",
					"rpg_database"
				) $databaseBackup | Out-Null
			}
			catch {
				throw "Installation failed: $installationError Database recovery also failed: $($_.Exception.Message) Keep the backup at $databaseBackup for manual recovery."
			}
			throw "Installation failed: $installationError The previous database was restored from $databaseBackup."
		}

		try {
			Invoke-CheckedProcess $mysql @(
				"--user=root",
				"--execute",
				"DROP DATABASE IF EXISTS rpg_database"
			) $null | Out-Null
		}
		catch {
			throw "Installation failed: $installationError Could not remove the partial database: $($_.Exception.Message)"
		}
	}
	throw "Installation failed: $installationError"
}

Write-Host "Backend installed successfully."
Write-Host "API URL: http://127.0.0.1/rpg_api/"
if ($apiExisted) {
	Write-Host "Previous API files backed up to $apiBackup"
}
if ($databaseExisted) {
	Write-Host "Previous database backed up to $databaseBackup"
}
Write-Warning "The database was imported as provided; it may contain existing account and save data."
