function New-AgenceUsers {

    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory)][ValidateScript({ Test-Path $_ -PathType Leaf })][string]$CsvPath,
        [Parameter(Mandatory)][string]$DomainDN,
        [Parameter(Mandatory)][string]$DomainName,
        [Parameter(Mandatory)][string]$Server,
        [Parameter(Mandatory)][PSCredential]$Credential
    )
    try {
        # Lecture du CSV
        $employes = @(Import-Csv -Path $CsvPath -ErrorAction Stop)

        # Verifie que les colonnes attendues sont presentes
        $colonnes = $employes[0].PSObject.Properties.Name | ForEach-Object { $_.Trim() }
$manquantes = "Prenom","Nom","Departement","Titre" | Where-Object { $_ -notin $colonnes }
if ($manquantes) {
    throw "Colonnes manquantes : $($manquantes -join ', ') (trouvees : $($colonnes -join ', '))"
}

        # Creation des OU , une par departement
        foreach ($dept in ($employes.Departement | Sort-Object -Unique)) {
            $ou = Get-ADOrganizationalUnit -Filter "Name -eq '$dept'" -Server $Server `
                    -Credential $Credential -ErrorAction Stop

            if ($ou) {
                # si il est deja la : on journalise et on passe
                Write-AgenceLog "OU $dept existe deja"
            }
            elseif ($PSCmdlet.ShouldProcess($dept, "Creer l'OU")) {
                New-ADOrganizationalUnit -Name $dept -Path $DomainDN -Server $Server `
                    -Credential $Credential -ErrorAction Stop
                Write-AgenceLog "OU $dept creee"
            }
        }

        # Creation des utilisateurs
        foreach ($e in $employes) {
            # Login : 1ere lettre du prenom + nom en minuscules
            $sam = ($e.Prenom.Substring(0,1) + $e.Nom).ToLower()

            try {
                # Si l'utilisateur existe deja, on passe au suivant
                if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -Server $Server `
                        -Credential $Credential -ErrorAction Stop) {
                    Write-AgenceLog "Utilisateur $sam existe deja"
                    continue
                }

                if ($PSCmdlet.ShouldProcess($sam, "Creer l'utilisateur")) {
                    # Mot de passe temporaire aleatoire 
                    $mdp = "Tmp-" + (Get-Random -Minimum 100000 -Maximum 999999) + "-Aa"

                    New-ADUser -Name "$($e.Prenom) $($e.Nom)" -GivenName $e.Prenom -Surname $e.Nom `
                        -SamAccountName $sam -UserPrincipalName "$sam@$DomainName" `
                        -Title $e.Titre -Department $e.Departement `
                        -Path "OU=$($e.Departement),$DomainDN" `
                        -AccountPassword (ConvertTo-SecureString $mdp -AsPlainText -Force) `
                        -ChangePasswordAtLogon $true -Enabled $true `
                        -Server $Server -Credential $Credential -ErrorAction Stop
                    Write-AgenceLog "Utilisateur $sam cree"
                }
            }
            catch {
                # Une erreur sur un utilisateur ne bloque pas les autres
                Write-AgenceLog "Echec pour $sam : $($_.Exception.Message)"
            }
        }
    }
    catch {
        throw "New-AgenceUsers a echoue : $($_.Exception.Message)"
    }
    finally {
        Write-Verbose "Fin de New-AgenceUsers"
    }
}

function Add-AgenceDnsRecords {
   
    [CmdletBinding(SupportsShouldProcess = $true)]
    param(
        [Parameter(Mandatory)][ValidateScript({ Test-Path $_ -PathType Leaf })][string]$CsvPath,
        [Parameter(Mandatory)][string]$ZoneName,
        [Parameter(Mandatory)][CimSession]$CimSession
    )
    try {
        foreach ($s in (Import-Csv -Path $CsvPath -ErrorAction Stop)) {
            try {
                # Verifie si l'enregistrement existe deja
                $existe = Get-DnsServerResourceRecord -ZoneName $ZoneName -Name $s.Nom `
                            -RRType A -CimSession $CimSession -ErrorAction SilentlyContinue

                if ($existe) {
                    Write-AgenceLog "DNS $($s.Nom) existe deja"
                }
                elseif ($PSCmdlet.ShouldProcess($s.Nom, "Creer l'enregistrement A")) {
                    # Cree l'enregistrement A dans la zone
                    Add-DnsServerResourceRecordA -ZoneName $ZoneName -Name $s.Nom `
                        -IPv4Address $s.IP -CimSession $CimSession -ErrorAction Stop
                    Write-AgenceLog "DNS $($s.Nom) -> $($s.IP) cree"
                }
            }
            catch {
                # Une erreur sur un serveur ne bloque pas les autres
                Write-AgenceLog "Echec DNS $($s.Nom) : $($_.Exception.Message)"
            }
        }
    }
    catch {
        throw "Add-AgenceDnsRecords a echoue : $($_.Exception.Message)"
    }
    finally {
        Write-Verbose "Fin de Add-AgenceDnsRecords"
    }
}