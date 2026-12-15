function Test-AgenceConnexion {

    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Server,
        [Parameter(Mandatory)][PSCredential]$Credential
    )
    try {
        # Charge le module AD (RSAT)
        Import-Module ActiveDirectory -ErrorAction Stop

        # Test d'acces au domaine
        Get-ADDomain -Server $Server -Credential $Credential -ErrorAction Stop | Out-Null
        Write-AgenceLog "Active Directory accessible"

        # Ouvre la session CIM (reutilisee pour le DNS)
        $session = New-CimSession -ComputerName $Server -Credential $Credential -ErrorAction Stop
        Write-AgenceLog "CimSession ouverte"

        # Renvoie la session
        return $session
    }
    catch {
        throw "Connexion impossible : $($_.Exception.Message)"
    }
    finally {
        Write-Verbose "Fin de Test-AgenceConnexion"
    }
}