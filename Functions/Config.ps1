function Write-AgenceLog {
    <#
    .SYNOPSIS
        Affiche un message et l'ecrit dans Logs\agence.log.
    .PARAMETER Message
        Texte a journaliser.
    .EXAMPLE
        Write-AgenceLog -Message "Demarrage"
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Message
    )
    # Dossier Logs a la racine du projet (cree s'il n'existe pas)
    $dossier = Join-Path (Split-Path $PSScriptRoot -Parent) "Logs"
    if (-not (Test-Path $dossier)) { New-Item -ItemType Directory -Path $dossier | Out-Null }

    # Ligne = date + message
    $ligne = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $Message"
    Add-Content -Path "$dossier\agence.log" -Value $ligne
    Write-Host $ligne
}

function Get-AgenceConfig {
    <#
    .SYNOPSIS
        Charge et verifie config.json.
    .PARAMETER Path
        Chemin de config.json.
    .PARAMETER BasePath
        Dossier du projet (pour les chemins relatifs).
    .EXAMPLE
        $config = Get-AgenceConfig -Path .\config.json -BasePath $PWD.Path
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][ValidateScript({ Test-Path $_ -PathType Leaf })][string]$Path,
        [Parameter(Mandatory)][string]$BasePath
    )
    try {
        # Lit le fichier JSON (erreur si le JSON est invalide)
        $config = Get-Content $Path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop

        # Verifie que les cles obligatoires sont renseignees
        $cles = "DomainControllerIP","DomainName","DomainDN","CredentialFile",
                "CsvEmployes","CsvServeurs","ReportDirectory","DiskWarningThresholdGB"
        foreach ($cle in $cles) {
            if ([string]::IsNullOrWhiteSpace([string]$config.$cle)) {
                throw "Cle manquante dans config.json : $cle"
            }
        }

        # Chemins relatifs -> chemins complets (une seule fois)
        foreach ($cle in "CsvEmployes","CsvServeurs","ReportDirectory") {
            if (-not [System.IO.Path]::IsPathRooted($config.$cle)) {
                $config.$cle = [System.IO.Path]::GetFullPath((Join-Path $BasePath $config.$cle))
            }
        }

        # Verifie que les CSV existent et ne sont pas vides
        foreach ($csv in $config.CsvEmployes, $config.CsvServeurs) {
            if (-not (Test-Path $csv)) { throw "CSV introuvable : $csv" }
            if (@(Import-Csv $csv).Count -eq 0) { throw "CSV vide : $csv" }
        }

        # Cree le dossier des rapports s'il n'existe pas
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
    <#
    .SYNOPSIS
        Recupere les identifiants admin (fichier XML ou saisie).
    .PARAMETER CredentialFile
        Chemin du fichier XML des identifiants.
    .EXAMPLE
        $cred = Get-AgenceCredential -CredentialFile C:\Temp\AdminCreds.xml
    #>
    [CmdletBinding()]
    [OutputType([PSCredential])]
    param(
        [Parameter(Mandatory)][string]$CredentialFile
    )
    try {
        # Si le fichier existe, on l'importe (mot de passe chiffre)
        if (Test-Path $CredentialFile) {
            return Import-Clixml -Path $CredentialFile -ErrorAction Stop
        }

        # Sinon on demande les identifiants
        $cred = Get-Credential -Message "Compte admin (ex: LAB\Administrator)"
        if (-not $cred) { throw "Aucun identifiant saisi" }

        # Proposition de sauvegarde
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
