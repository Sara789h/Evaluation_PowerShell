function Invoke-AgenceAudit {
    <#
    .SYNOPSIS
        Audite les serveurs (reseau, disque, services) et exporte un CSV.
    .PARAMETER Config
        Objet de configuration retourne par Get-AgenceConfig.
    .PARAMETER Credential
        Identifiants administrateur.
    .EXAMPLE
        Invoke-AgenceAudit -Config $config -Credential $cred
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][PSCustomObject]$Config,
        [Parameter(Mandatory)][PSCredential]$Credential
    )
    $resultats = @()
    try {
        foreach ($s in (Import-Csv -Path $Config.CsvServeurs -ErrorAction Stop)) {
            $session = $null
            # Valeurs par defaut
            $dns = $false; $disque = $null; $svcDns = "N/A"; $svcNtds = "N/A"; $statut = "INJOIGNABLE"
            try {
                # Tests reseau
                $dns = [bool](Resolve-DnsName -Name "$($s.Nom).$($Config.DomainName)" `
                        -Server $Config.DomainControllerIP -ErrorAction SilentlyContinue)
                $ping  = Test-Connection -ComputerName $s.IP -Count 1 -Quiet
                $winrm = (Test-NetConnection -ComputerName $s.IP -Port 5985 -WarningAction SilentlyContinue).TcpTestSucceeded
                $rdp   = (Test-NetConnection -ComputerName $s.IP -Port 3389 -WarningAction SilentlyContinue).TcpTestSucceeded

                # Audit distant seulement si WinRM repond
                if ($winrm) {
                    $session = New-CimSession -ComputerName $s.IP -Credential $Credential -ErrorAction Stop

                    # Disque C: libre en Go
                    $d = Get-CimInstance -CimSession $session -ClassName Win32_LogicalDisk `
                            -Filter "DeviceID='C:'" -ErrorAction Stop
                    $disque = [math]::Round($d.FreeSpace / 1GB, 2)

                    # Services DNS et NTDS
                    $svcDns  = (Get-CimInstance -CimSession $session -ClassName Win32_Service `
                                -Filter "Name='DNS'").State
                    $svcNtds = (Get-CimInstance -CimSession $session -ClassName Win32_Service `
                                -Filter "Name='NTDS'").State

                    # ALERTE si disque sous le seuil
                    $statut = if ($disque -lt $Config.DiskWarningThresholdGB) { "ALERTE" } else { "OK" }
                }
            }
            catch {
                Write-AgenceLog "Erreur audit $($s.Nom) : $($_.Exception.Message)"
                $statut = "ERREUR"
            }
            finally {
                # Fermeture de la session du serveur
                if ($session) { Remove-CimSession -CimSession $session }
            }

            $resultats += [PSCustomObject]@{
                Serveur = $s.Nom; IP = $s.IP; DNS = $dns; Ping = $ping
                WinRM = $winrm; RDP = $rdp; DisqueC_Go = $disque
                Service_DNS = $svcDns; Service_NTDS = $svcNtds; Statut = $statut
            }
        }

        # Rapport horodate
        $fichier = Join-Path $Config.ReportDirectory ("Audit_Agence_{0}.csv" -f (Get-Date -Format "yyyyMMdd_HHmm"))
        $resultats | Export-Csv -Path $fichier -NoTypeInformation -Delimiter ";" -ErrorAction Stop
        Write-AgenceLog "Rapport genere : $fichier"
        return $resultats 
    }
    catch {
        throw "Invoke-AgenceAudit a echoue : $($_.Exception.Message)"
    }
    finally {
        Write-Verbose "Fin de Invoke-AgenceAudit"
    }
}