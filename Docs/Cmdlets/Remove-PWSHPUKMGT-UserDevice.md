---
document type: cmdlet
external help file: POSH-UserPukMGT-Help.xml
HelpUri: ''
Locale: en-US
Module Name: POSH-UserPukMGT
ms.date: 07/08/2026
PlatyPS schema version: 2024-05-01
title: Remove-PWSHPUKMGT-UserDevice
---

# Remove-PWSHPUKMGT-UserDevice

## SYNOPSIS

Removes the user/device/PUK record for a user.

## SYNTAX

### __AllParameterSets

```
Remove-PWSHPUKMGT-UserDevice [-Identity] <string> [-Server <string>] [-WhatIf] [-Confirm]
 [<CommonParameters>]
```

## DESCRIPTION

Resolves the given identity in Active Directory and removes its PWSHPUKMGT record from the
configured hosting backend (flat file or Active Directory).
Throws if no record exists.
This cmdlet requires confirmation by default (`ConfirmImpact = High`); pass `-Confirm:$false`
to suppress the prompt in unattended/automation scenarios.

## EXAMPLES

### EXAMPLE 1

Remove-PWSHPUKMGT-UserDevice -Identity 'alice'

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

### -Identity

A SamAccountName, UserPrincipalName, or DistinguishedName identifying the user.
Accepts
pipeline input, including AD user objects.

```yaml
Type: System.String
DefaultValue: ''
SupportsWildcards: false
Aliases:
- SamAccountName
- UserPrincipalName
- DistinguishedName
ParameterSets:
- Name: (All)
  Position: 0
  IsRequired: true
  ValueFromPipeline: true
  ValueFromPipelineByPropertyName: true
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

### System.String

## OUTPUTS

## NOTES

## RELATED LINKS

None.
