---
document type: cmdlet
external help file: POSH-UserPukMGT-Help.xml
HelpUri: ''
Locale: en-US
Module Name: POSH-UserPukMGT
ms.date: 07/08/2026
PlatyPS schema version: 2024-05-01
title: Restore-PWSHPUKMGT-Data
---

# Restore-PWSHPUKMGT-Data

## SYNOPSIS

Restores PWSHPUKMGT records from a CMS-encrypted backup file.

## SYNTAX

### __AllParameterSets

```
Restore-PWSHPUKMGT-Data [-Path] <string> [-Force] [-Server <string>] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## DESCRIPTION

Decrypts a backup file produced by Backup-PWSHPUKMGT-Data and writes its records into the
currently configured hosting backend.
Restore only targets the same hosting model the
backup was taken from -- restoring a flat-file backup into an Active Directory-configured
instance (or vice versa) is not supported and fails fast.

## EXAMPLES

### EXAMPLE 1

Restore-PWSHPUKMGT-Data -Path 'D:\Backups\pukdata-2026-07-07.json.cms'

## PARAMETERS

### -Confirm

Prompts you for confirmation before running the cmdlet.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- cf
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Force

Overwrite existing records for identities already present in the target backend.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: False
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Path

Path to the encrypted backup file.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -Server

The domain controller to run the underlying LDAP requests against.
Defaults to the value
configured in hosting.activeDirectory.server, or, if that is not set either, to the primary
domain controller (PDC emulator) of the current domain.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases: []
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### -WhatIf

Runs the command in a mode that only reports what would happen without performing the actions.

```yaml
Type: System.Management.Automation.SwitchParameter
DefaultValue: ''
SupportsWildcards: false
Aliases:
- wi
ParameterSets:
- Name: (All)
  Position: Named
  IsRequired: false
  ValueFromPipeline: false
  ValueFromPipelineByPropertyName: false
  ValueFromRemainingArguments: false
DontShow: false
AcceptedValues: []
HelpMessage: ''
```

### CommonParameters

This cmdlet supports the common parameters: -Debug, -ErrorAction, -ErrorVariable,
-InformationAction, -InformationVariable, -OutBuffer, -OutVariable, -PipelineVariable,
-ProgressAction, -Verbose, -WarningAction, and -WarningVariable. For more information, see
[about_CommonParameters](https://go.microsoft.com/fwlink/?LinkID=113216).

## INPUTS

## OUTPUTS

## NOTES

## RELATED LINKS

None.
