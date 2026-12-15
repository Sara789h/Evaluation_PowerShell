function Write-AgenceLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Message
    )

    $dossier = Join-Path (Split-Path $PSScriptRoot -Parent) "Logs" #si le dossier de logs  ne'existe pas on le crée 
    if (-not (Test-Path $dossier)) { New-Item -ItemType Directory -Path $dossier | Out-Null }

    $ligne = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
    Add-Content -Path "$dossier\agence.log" -Value $ligne
    Write-Host $ligne
}

function Get-AgenceConfig {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateScript({ Test-Path $_ -PathType Leaf })][string]$Path,
        [Parameter(Mandatory)][string]$BasePath
    )
    try {
        # Charge le fichier et verifie les parametres obligatoires.
        $config = Get-Content $Path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop

        $cles = "DomainControllerIP","DomainName","DomainDN","CredentialFile",
                "CsvEmployes","CsvServeurs","ReportDirectory","DiskWarningThresholdGB"
        foreach ($cle in $cles) {
            if ([string]::IsNullOrWhiteSpace([string]$config.$cle)) {
                throw "Cle manquante dans config.json : $cle"
            }
        }

        foreach ($cle in "CsvEmployes","CsvServeurs","ReportDirectory") {
            $config.$cle = Join-Path $BasePath $config.$cle
        }

        # Verifie que les donnees CSV sont disponibles avant de continuer.
        foreach ($csv in $config.CsvEmployes, $config.CsvServeurs) {
            if (-not (Test-Path $csv)) { throw "CSV introuvable : $csv" }
            if (@(Import-Csv $csv).Count -eq 0) { throw "CSV vide : $csv" }
        }

        if (-not (Test-Path $config.ReportDirectory)) {
            New-Item -ItemType Directory -Path $config.ReportDirectory -ErrorAction Stop | Out-Null
        }
        return $config
    }
    catch {
        throw "Configuration invalide : $($_.Exception.Message)"
    }
    finally {
        Write-Verbose "Fin de Get-AgenceConfig"
    }
}

function Get-AgenceCredential {
    [CmdletBinding()]
    [OutputType([PSCredential])]
    param(
        [Parameter(Mandatory)][securestring]$CredentialFile
    )
    try {
        # Reutilise les identifiants sauvegardes, sinon il les demande a l'utilisateur.
        if (Test-Path $CredentialFile) {
            return Import-Clixml -Path $CredentialFile -ErrorAction Stop
        }

        $cred = Get-Credential -Message "Compte admin (ex: LAB\Administrateur)"
        if (-not $cred) { throw "Aucun identifiant saisi" }

        if ((Read-Host "Sauvegarder les identifiants ? (O/N)") -eq "O") {
            New-Item -ItemType Directory -Path (Split-Path $CredentialFile) -Force | Out-Null
            $cred | Export-Clixml -Path $CredentialFile -ErrorAction Stop
        }
        return $cred
    }
    catch {
        throw "Identifiants impossibles : $($_.Exception.Message)"
    }
    finally {
        Write-Verbose "Fin de Get-AgenceCredential"
    }
}