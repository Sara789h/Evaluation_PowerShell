# Outil d'automatisation d'une agence (PowerShell)

Ce projet permet d'automatiser plusieurs tâches d'administration d'une agence depuis un poste Windows 11 : configuration d'Active Directory, création des utilisateurs, gestion du DNS et audit des serveurs.

## Fonctionnalités

L'outil réalise trois étapes :

### 1. Vérification des prérequis
- Vérification du fichier `config.json` et des fichiers CSV.
- Vérification des identifiants.
- Test de connexion au contrôleur de domaine avec une CimSession.

### 2. Provisionnement
- Création des OU et des utilisateurs dans Active Directory à partir de `employes.csv`.
- Création des enregistrements DNS de type A à partir de `serveurs.csv`.

### 3. Audit
- Test DNS et ping des serveurs.
- Vérification des ports 5985 (WinRM) et 3389 (RDP).
- Vérification de l'espace disque C:.
- Vérification de l'état des services DNS et NTDS.
- Génération d'un rapport CSV horodaté dans `Reports\`.

## Organisation du projet

```text
Main.ps1
config.json
Functions\
  Config.ps1
  Connexion.ps1
  Provisionnement.ps1
  Audit.ps1
Data\
  employes.csv
  serveurs.csv
Logs\
Reports\
```

- `Main.ps1` : script principal qui lance les différentes étapes.
- `config.json` : contient les paramètres de configuration.
- `Functions\` : contient les fonctions PowerShell.
- `Data\` : contient les fichiers CSV des employés et des serveurs.
- `Logs\` : contient les journaux d'exécution.
- `Reports\` : contient les rapports d'audit.

## Prérequis

- Windows 11 avec PowerShell 5.1.
- PowerShell ouvert en administrateur.
- Modules RSAT Active Directory et DNS installés :

```powershell
Add-WindowsCapability -Online -Name "Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0"
Add-WindowsCapability -Online -Name "Rsat.Dns.Tools~~~~0.0.1.0"
```

- WinRM activé sur le contrôleur de domaine.
- Un compte administrateur du domaine.

Le poste n'étant pas dans le domaine, il faut ajouter l'adresse IP du contrôleur de domaine dans les hôtes de confiance :

```powershell
Start-Service WinRM
Set-Item WSMan:\localhost\Client\TrustedHosts -Value "192.168.204.159" -Force
```

Sur le contrôleur de domaine, les rôles AD DS et DNS doivent être installés et WinRM activé :

```powershell
Enable-PSRemoting -Force
```

## Configuration

Avant de lancer le script, il faut adapter :
- `config.json` : adresse IP du DC, nom de domaine et seuil d'espace disque.
- `employes.csv` : liste des utilisateurs à créer.
- `serveurs.csv` : liste des serveurs à auditer et à ajouter au DNS.

## Exécution

Ouvrir PowerShell dans le dossier du projet et exécuter :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

Pour lancer une simulation (aucune modification n'est effectuée) :

```powershell
.\Main.ps1 -Simulation
```

Pour lancer l'exécution réelle :

```powershell
.\Main.ps1
```

Lors du premier lancement, les identifiants du domaine sont demandés avec `Get-Credential`. Ils peuvent être enregistrés pour les prochaines exécutions avec `Export-Clixml`. Le fichier est chiffré et utilisable uniquement avec le même compte Windows sur le même poste.

Si un prérequis échoue, le script s'arrête avec un message d'erreur.

## Sécurité

- Aucun mot de passe n'est stocké en clair dans le projet.
- Les mots de passe temporaires des utilisateurs sont générés automatiquement.
- Les utilisateurs doivent changer leur mot de passe à la première connexion.
- Les fichiers sensibles et les dossiers `Logs\` et `Reports\` sont exclus de Git grâce au `.gitignore`.

## Utilisation de l'IA

J'ai utilisé l'IA pour m'aider à déboguer le code, trouver et corriger certaines erreurs.